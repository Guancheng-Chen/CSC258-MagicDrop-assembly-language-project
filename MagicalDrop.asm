##############################################################################
# Magical Drop -- a bubble-matching puzzle game in MIPS assembly
#
# Authors: Guancheng Chen, Tianle Duan
#
# Bitmap display settings
# - Unit width in pixels:       8
# - Unit height in pixels:      8
# - Display width in pixels:    512
# - Display height in pixels:   512
# - Base address for display:   0x10008000 ($gp)
#
# Features: timed rows that speed up, three difficulty levels (a fifth colour
#           on Hard), next-row preview, flood-fill clears, gravity (bubbles
#           float up), chain reactions, flashing aim line, pixel-font score and
#           best score, pause, game over screen with retry, animations, sound
#           effects and background music.
# Controls: 1/2/3 pick difficulty, a/d move, s grab, w throw, p pause,
#           m music on/off, r retry (game over screen), q quit
##############################################################################
    .data
grid:        .space 98        # 14 rows x 7 cols, index = row*7 + col, 0 = empty, 1..5 = colour
    .align 2                  # pad to a multiple of 4 so the words below are aligned
player_col:  .word 3          # column of the player, 0..6
palette:     .word 0x1a0633, 0xff2e63, 0x39ff14, 0x2de2ff, 0xffe14d, 0xb44dff   # colour for index 0..5
##############################################################################
# Immutable Data
##############################################################################
# Address of the bitmap display
ADDR_DSPL:
    .word 0x10008000
# Address of the keyboard
ADDR_KBRD:
    .word 0xffff0000

##############################################################################
# Mutable Data
##############################################################################

player_palette: .word 0x000000, 0xffd9a0, 0x2de2ff, 0x7b2cbf
player_sprite:  .byte 0, 1, 1, 0, 1, 2, 2, 1, 0, 2, 2, 0, 0, 3, 3, 0
    .align 2
held_colour:    .word 0
held_count:     .word 0
key_count:      .word 0

# ---- Score, difficulty, timers and display state ----
marks:          .space 98     # 1 = bubble is part of the current match
preview_row:    .space 7      # colours of the next row (preview)
    .align 2
score:          .word 0
best_score:     .word 0
difficulty:     .word 1       # 1 = easy, 2 = medium, 3 = hard
num_colours:    .word 4       # 4, or 5 on hard
row_timer:      .word 0       # frames since the last row advance
row_interval:   .word 1800    # frames between timed row advances
intervals:      .word 0, 1800, 1200, 720 # start interval per difficulty
paused:         .word 0
game_over:      .word 0
pop_flash:      .word 0       # 1 = draw marked bubbles white
frame_count:    .word 0
sound_on:       .word 1       # set to 0 if the simulator has no MIDI support
music_on:       .word 1       # toggled with m
music_pos:      .word 0       # index of the next note
music_wait:     .word 0       # frames until the next note
last_score:     .word -1      # value drawn last frame (-1 = redraw)
last_best:      .word -1
last_paused:    .word -1
preview_dirty:  .word 1       # 1 = redraw the preview
cell_cache:     .space 98     # what each cell showed last frame (0xff = redraw)
    .align 2

# 3x5 font, one word per glyph, bit 14 = top-left, row by row
font:
    .word 0x7b6f, 0x2c97, 0x73e7, 0x73cf, 0x5bc9, 0x79cf   # 012345
    .word 0x79ef, 0x7249, 0x7bef, 0x7bcf, 0x2bed, 0x6bae   # 6789AB
    .word 0x7927, 0x6b6e, 0x79e7, 0x79a4, 0x796f, 0x5bed   # CDEFGH
    .word 0x7497, 0x126f, 0x5bad, 0x4927, 0x5fed, 0x6b6d   # IJKLMN
    .word 0x7b6f, 0x7be4, 0x7b73, 0x6bad, 0x79cf, 0x7492   # OPQRST
    .word 0x5b6f, 0x5b6a, 0x5bfd, 0x5aad, 0x5a92, 0x72a7   # UVWXYZ

# background music (our own composition): Am-F-C-G-Am-F-G-E, 8 steps per bar.
# each step: lead, bass, pad1, pad2, pad3 (MIDI pitches, 0 = none), length in frames
melody:
    .word 69, 45, 57, 60, 64, 8, 76, 57, 0, 0, 0, 8
    .word 72, 45, 0, 0, 0, 8, 81, 57, 0, 0, 0, 8
    .word 76, 45, 0, 0, 0, 8, 72, 57, 0, 0, 0, 8
    .word 81, 45, 0, 0, 0, 8, 76, 57, 0, 0, 0, 8
    .word 65, 41, 53, 57, 60, 8, 72, 53, 0, 0, 0, 8
    .word 69, 41, 0, 0, 0, 8, 77, 53, 0, 0, 0, 8
    .word 72, 41, 0, 0, 0, 8, 69, 53, 0, 0, 0, 8
    .word 77, 41, 0, 0, 0, 8, 72, 53, 0, 0, 0, 8
    .word 67, 48, 55, 60, 64, 8, 76, 60, 0, 0, 0, 8
    .word 72, 48, 0, 0, 0, 8, 79, 60, 0, 0, 0, 8
    .word 76, 48, 0, 0, 0, 8, 72, 60, 0, 0, 0, 8
    .word 79, 48, 0, 0, 0, 8, 76, 60, 0, 0, 0, 8
    .word 67, 43, 55, 59, 62, 8, 74, 55, 0, 0, 0, 8
    .word 71, 43, 0, 0, 0, 8, 79, 55, 0, 0, 0, 8
    .word 74, 43, 0, 0, 0, 8, 71, 55, 0, 0, 0, 8
    .word 79, 43, 0, 0, 0, 8, 74, 55, 0, 0, 0, 8
    .word 76, 45, 57, 60, 64, 8, 0, 57, 0, 0, 0, 8
    .word 76, 45, 0, 0, 0, 8, 74, 57, 0, 0, 0, 8
    .word 72, 45, 0, 0, 0, 8, 0, 57, 0, 0, 0, 8
    .word 69, 45, 0, 0, 0, 8, 72, 57, 0, 0, 0, 8
    .word 77, 41, 53, 57, 60, 8, 0, 53, 0, 0, 0, 8
    .word 76, 41, 0, 0, 0, 8, 74, 53, 0, 0, 0, 8
    .word 72, 41, 0, 0, 0, 8, 0, 53, 0, 0, 0, 8
    .word 69, 41, 0, 0, 0, 8, 0, 53, 0, 0, 0, 8
    .word 74, 43, 55, 59, 62, 8, 0, 55, 0, 0, 0, 8
    .word 74, 43, 0, 0, 0, 8, 72, 55, 0, 0, 0, 8
    .word 71, 43, 0, 0, 0, 8, 0, 55, 0, 0, 0, 8
    .word 67, 43, 0, 0, 0, 8, 71, 55, 0, 0, 0, 8
    .word 68, 40, 52, 56, 59, 8, 71, 52, 0, 0, 0, 8
    .word 76, 40, 0, 0, 0, 8, 0, 52, 0, 0, 0, 8
    .word 80, 40, 0, 0, 0, 8, 0, 52, 0, 0, 0, 8
    .word 76, 40, 0, 0, 0, 8, 0, 52, 0, 0, 0, 8
melody_len:     .word 64
jingle:         .word 57, 64, 69, 72, 76, 81, 88, 0   # start-of-game arpeggio

# title art: sunset rows (y, half width, colour), grid lines
sun_rows:
    .word 20, 4, 0xffe14d
    .word 21, 6, 0xffd352
    .word 22, 8, 0xffc558
    .word 23, 9, 0xffb75e
    .word 24, 10, 0xffa963
    .word 25, 11, 0xff9c69
    .word 26, 12, 0xff8e6f
    .word 27, 13, 0xff8074
    .word 29, 14, 0xff6580
    .word 31, 14, 0xff498b
    .word 33, 14, 0xff2e97
sun_len:        .word 11
grid_ys:        .word 34, 36, 38, 41, 45, 50, 56, 63   # horizon + floor lines
grid_xs:        .word -88, -56, -24, 8, 40, 72, 104, 136, 152   # floor lines at the bottom row

s_magical:  .asciiz "MAGICAL"
s_drop:     .asciiz "DROP"
s_easy:     .asciiz "1 EASY"
s_med:      .asciiz "2 MED"
s_hard:     .asciiz "3 HARD"
s_quit:     .asciiz "Q QUIT"
s_next:     .asciiz "NEXT"
s_score:    .asciiz "SCORE"
s_best:     .asciiz "BEST"
s_paused:   .asciiz "PAUSED"
s_blank:    .asciiz "      "
s_game:     .asciiz "GAME"
s_over:     .asciiz "OVER"
s_retry:    .asciiz "R RETRY"
s_lv1:      .asciiz "EASY"
s_lv2:      .asciiz "MED"
s_lv3:      .asciiz "HARD"

##############################################################################
# Code
##############################################################################
	.text
	.globl main

main:
restart:
    jal  title_screen     # pick a difficulty
    jal  new_game         # reset every piece of game state
game_loop:
    jal  check_input
    lw   $t0, game_over
    bne  $t0, $zero, to_game_over
    lw   $t0, paused
    bne  $t0, $zero, loop_draw     # paused: no timers
    jal  tick_row_timer
    lw   $t0, game_over
    bne  $t0, $zero, to_game_over
loop_draw:
    jal  draw_scene       # redraw the scene
    jal  wait_frame       # music + 16 ms sleep
    j    game_loop
to_game_over:
    jal  game_over_screen # returns when r is pressed
    j    restart

##############################################################################
# Timing, sound and music
##############################################################################

# wait_frame: advance the music, count the frame and sleep 16 ms (about 60 Hz)
wait_frame:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    jal  music_tick
    la   $t0, frame_count
    lw   $t1, 0($t0)
    addi $t1, $t1, 1
    sw   $t1, 0($t0)
    li   $v0, 32
    li   $a0, 16
    syscall
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# wait_frames: $a0 = number of frames to wait (used by animations)
wait_frames:
    addi $sp, $sp, -8
    sw   $ra, 4($sp)
    sw   $s0, 0($sp)
    move $s0, $a0
wf_loop:
    blez $s0, wf_done
    jal  wait_frame
    addi $s0, $s0, -1
    j    wf_loop
wf_done:
    lw   $s0, 0($sp)
    lw   $ra, 4($sp)
    addi $sp, $sp, 8
    jr   $ra

# music_tick: when the current step is over, play the next step of the song:
# a saw-wave lead, a synth bass jumping octaves, and a pad chord at each bar.
music_tick:
    lw   $t0, sound_on
    beq  $t0, $zero, mt_done
    lw   $t0, music_on
    beq  $t0, $zero, mt_done
    lw   $t0, paused
    bne  $t0, $zero, mt_done
    la   $t1, music_wait
    lw   $t2, 0($t1)
    blez $t2, mt_play
    addi $t2, $t2, -1     # current step still playing
    sw   $t2, 0($t1)
    j    mt_done
mt_play:
    la   $t3, music_pos
    lw   $t4, 0($t3)      # $t4 = step index
    li   $t6, 24          # 6 words per step
    mul  $t6, $t4, $t6
    la   $t5, melody
    add  $t5, $t5, $t6    # $t5 = address of this step
    lw   $t7, 20($t5)     # length in frames
    addi $t8, $t7, -1
    sw   $t8, 0($t1)      # frames to wait before the next step
    sll  $t7, $t7, 4      # $t7 = duration in ms (frames * 16)
    addi $t4, $t4, 1
    lw   $t8, melody_len
    blt  $t4, $t8, mt_store
    li   $t4, 0           # loop the song
mt_store:
    sw   $t4, 0($t3)
    lw   $a0, 0($t5)      # lead
    beq  $a0, $zero, mt_bass
    move $a1, $t7
    li   $a2, 81          # sawtooth lead
    li   $a3, 22
    li   $v0, 31          # MIDI out (does not block)
    syscall
mt_bass:
    lw   $a0, 4($t5)      # bass
    beq  $a0, $zero, mt_pad
    move $a1, $t7
    li   $a2, 38          # synth bass
    li   $a3, 30
    li   $v0, 31
    syscall
mt_pad:
    lw   $a0, 8($t5)      # pad chord (only on the first step of a bar)
    beq  $a0, $zero, mt_done
    sll  $a1, $t7, 3      # lasts the whole bar (8 steps)
    li   $a2, 89          # warm pad
    li   $a3, 15
    li   $v0, 31
    syscall
    lw   $a0, 12($t5)
    li   $v0, 31
    syscall
    lw   $a0, 16($t5)
    li   $v0, 31
    syscall
mt_done:
    jr   $ra

# start_jingle: short rising arpeggio when a game starts, then the song
# restarts from its first bar.
start_jingle:
    addi $sp, $sp, -8
    sw   $ra, 4($sp)
    sw   $s0, 0($sp)
    la   $s0, jingle
sj_loop:
    lw   $a0, 0($s0)
    beq  $a0, $zero, sj_done
    li   $a1, 250
    li   $a2, 81          # same sawtooth lead as the song
    jal  play_sound
    li   $a0, 5
    jal  wait_frames
    addi $s0, $s0, 4
    j    sj_loop
sj_done:
    la   $t0, music_pos
    sw   $zero, 0($t0)
    la   $t0, music_wait
    li   $t1, 10
    sw   $t1, 0($t0)
    lw   $s0, 0($sp)
    lw   $ra, 4($sp)
    addi $sp, $sp, 8
    jr   $ra

# play_sound: $a0 = pitch, $a1 = duration (ms), $a2 = instrument
play_sound:
    lw   $t0, sound_on
    beq  $t0, $zero, ps_done
    li   $a3, 100
    li   $v0, 31
    syscall
ps_done:
    jr   $ra

##############################################################################
# Screens
##############################################################################

# title_screen: show the title and wait for 1, 2 or 3 (q quits)
title_screen:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    jal  clear_screen
    jal  draw_title_art
    li   $a0, 17          # menu plate: pink frame ...
    li   $a1, 34
    li   $a2, 31
    li   $a3, 27
    li   $t9, 0xff71ce
    jal  draw_rect
    li   $a0, 18          # ... filled with the background colour
    li   $a1, 35
    li   $a2, 29
    li   $a3, 25
    li   $t9, 0x1a0633
    jal  draw_rect
    li   $a0, 18
    li   $a1, 3
    la   $a2, s_magical
    li   $a3, 0xff71ce
    jal  draw_text
    li   $a0, 24
    li   $a1, 10
    la   $a2, s_drop
    li   $a3, 0x2de2ff
    jal  draw_text
    li   $a0, 21
    li   $a1, 36
    la   $a2, s_easy
    li   $a3, 0x39ff14
    jal  draw_text
    li   $a0, 21
    li   $a1, 42
    la   $a2, s_med
    li   $a3, 0xffe14d
    jal  draw_text
    li   $a0, 21
    li   $a1, 48
    la   $a2, s_hard
    li   $a3, 0xff2e63
    jal  draw_text
    li   $a0, 21
    li   $a1, 54
    la   $a2, s_quit
    li   $a3, 0x8a6fb0
    jal  draw_text
ts_loop:
    jal  wait_frame
    lw   $t0, ADDR_KBRD
    lw   $t1, 0($t0)
    beq  $t1, $zero, ts_loop
    lw   $t2, 4($t0)
    li   $t3, 0x71        # q
    beq  $t2, $t3, quit_game
    li   $t3, 0x31        # '1'
    blt  $t2, $t3, ts_loop
    li   $t3, 0x33        # '3'
    bgt  $t2, $t3, ts_loop
    addi $t2, $t2, -48    # '1'..'3' -> 1..3
    la   $t0, difficulty
    sw   $t2, 0($t0)
    jal  start_jingle
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# draw_title_art: a retro sunset with stripes over a perspective grid floor
draw_title_art:
    addi $sp, $sp, -16
    sw   $ra, 12($sp)
    sw   $s0, 8($sp)
    sw   $s1, 4($sp)
    sw   $s2, 0($sp)
    la   $s0, sun_rows    # sun, one rectangle per row
    lw   $s1, sun_len
ta_sun:
    blez $s1, ta_hlines
    lw   $a1, 0($s0)      # y
    lw   $t5, 4($s0)      # half width
    lw   $t9, 8($s0)      # colour
    li   $a0, 32
    sub  $a0, $a0, $t5
    sll  $a2, $t5, 1
    li   $a3, 1
    jal  draw_rect
    addi $s0, $s0, 12
    addi $s1, $s1, -1
    j    ta_sun
ta_hlines:
    la   $s0, grid_ys     # horizon and floor lines across the screen
    li   $s1, 8
ta_h:
    blez $s1, ta_vlines
    li   $a0, 0
    lw   $a1, 0($s0)
    li   $a2, 64
    li   $a3, 1
    li   $t9, 0xff71ce
    li   $t0, 8
    beq  $s1, $t0, ta_h_draw      # first line (horizon) in pink
    li   $t9, 0x9d4edd    # floor in purple
ta_h_draw:
    jal  draw_rect
    addi $s0, $s0, 4
    addi $s1, $s1, -1
    j    ta_h
ta_vlines:
    la   $s0, grid_xs     # lines from the vanishing point (32, 34)
    li   $s1, 9
ta_v:
    blez $s1, ta_done
    lw   $t6, 0($s0)
    addi $t6, $t6, -32    # bottom x offset from the centre
    li   $s2, 35          # y
ta_v_row:
    li   $t0, 64
    beq  $s2, $t0, ta_v_next
    addi $t1, $s2, -34
    mul  $t1, $t1, $t6
    li   $t2, 29
    div  $t1, $t2
    mflo $a0
    addi $a0, $a0, 32     # x = 32 + offset * (y - 34) / 29
    bltz $a0, ta_v_skip
    li   $t0, 64
    bge  $a0, $t0, ta_v_skip
    move $a1, $s2
    li   $a2, 0x9d4edd
    jal  draw_unit
ta_v_skip:
    addi $s2, $s2, 1
    j    ta_v_row
ta_v_next:
    addi $s0, $s0, 4
    addi $s1, $s1, -1
    j    ta_v
ta_done:
    lw   $s2, 0($sp)
    lw   $s1, 4($sp)
    lw   $s0, 8($sp)
    lw   $ra, 12($sp)
    addi $sp, $sp, 16
    jr   $ra

# new_game: reset all game state for the chosen difficulty and draw the panel
new_game:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    la   $t0, grid
    la   $t1, marks
    li   $t2, 0
ng_clear:
    li   $t3, 98
    beq  $t2, $t3, ng_cleared
    add  $t4, $t0, $t2
    sb   $zero, 0($t4)
    add  $t4, $t1, $t2
    sb   $zero, 0($t4)
    addi $t2, $t2, 1
    j    ng_clear
ng_cleared:
    la   $t0, held_colour
    sw   $zero, 0($t0)
    la   $t0, held_count
    sw   $zero, 0($t0)
    la   $t0, key_count
    sw   $zero, 0($t0)
    la   $t0, score
    sw   $zero, 0($t0)
    la   $t0, row_timer
    sw   $zero, 0($t0)
    la   $t0, paused
    sw   $zero, 0($t0)
    la   $t0, game_over
    sw   $zero, 0($t0)
    la   $t0, pop_flash
    sw   $zero, 0($t0)
    la   $t0, player_col
    li   $t1, 3
    sw   $t1, 0($t0)
    lw   $t1, difficulty
    li   $t2, 4           # 4 colours ...
    li   $t3, 3
    bne  $t1, $t3, ng_colours
    li   $t2, 5           # ... or 5 on hard
ng_colours:
    la   $t0, num_colours
    sw   $t2, 0($t0)
    sll  $t2, $t1, 2
    la   $t0, intervals
    add  $t0, $t0, $t2
    lw   $t2, 0($t0)
    la   $t0, row_interval
    sw   $t2, 0($t0)
    la   $t0, cell_cache  # nothing has been drawn yet
    li   $t1, 0
    li   $t2, 0xff
ng_cache:
    li   $t3, 98
    beq  $t1, $t3, ng_cache_done
    add  $t4, $t0, $t1
    sb   $t2, 0($t4)
    addi $t1, $t1, 1
    j    ng_cache
ng_cache_done:
    li   $t1, -1
    la   $t0, last_score
    sw   $t1, 0($t0)
    la   $t0, last_best
    sw   $t1, 0($t0)
    la   $t0, last_paused
    sw   $t1, 0($t0)
    jal  init_grid
    jal  gen_next_row     # also sets preview_dirty
    jal  clear_screen
    jal  draw_walls       # the walls never change, so they are drawn once
    jal  draw_panel_static
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# game_over_screen: curtain animation, then GAME OVER until r (retry) or q
game_over_screen:
    addi $sp, $sp, -8
    sw   $ra, 4($sp)
    sw   $s0, 0($sp)
    jal  draw_scene       # show the bubble that reached row 13
    li   $a0, 43
    li   $a1, 900
    li   $a2, 19          # organ
    jal  play_sound
    li   $s0, 13          # grey curtain, bottom row first
go_curtain:
    bltz $s0, go_text
    li   $a0, 6
    sll  $a1, $s0, 2
    addi $a1, $a1, 4
    li   $a2, 28
    li   $a3, 4
    li   $t9, 0x3d0f5c
    jal  draw_rect
    li   $a0, 3
    jal  wait_frames
    addi $s0, $s0, -1
    j    go_curtain
go_text:
    li   $a0, 6
    li   $a1, 17
    li   $a2, 28
    li   $a3, 35
    li   $t9, 0x1a0633
    jal  draw_rect
    li   $a0, 13
    li   $a1, 20
    la   $a2, s_game
    li   $a3, 0xff71ce
    jal  draw_text
    li   $a0, 13
    li   $a1, 27
    la   $a2, s_over
    li   $a3, 0xff71ce
    jal  draw_text
    li   $a0, 6
    li   $a1, 38
    la   $a2, s_retry
    li   $a3, 0x2de2ff
    jal  draw_text
    li   $a0, 8
    li   $a1, 45
    la   $a2, s_quit
    li   $a3, 0x8a6fb0
    jal  draw_text
    jal  draw_panel       # final score and best
go_wait:
    jal  wait_frame
    lw   $t0, ADDR_KBRD
    lw   $t1, 0($t0)
    beq  $t1, $zero, go_wait
    lw   $t2, 4($t0)
    li   $t3, 0x71        # q
    beq  $t2, $t3, quit_game
    li   $t3, 0x72        # r
    bne  $t2, $t3, go_wait
    lw   $s0, 0($sp)
    lw   $ra, 4($sp)
    addi $sp, $sp, 8
    jr   $ra

##############################################################################
# Input
##############################################################################

check_input:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    lw   $t0, ADDR_KBRD
    lw   $t1, 0($t0)
    beq  $t1, $zero, input_done
    lw   $t2, 4($t0)
    li   $t3, 0x71
    beq  $t2, $t3, quit_game
    li   $t3, 0x70        # p: pause / resume
    beq  $t2, $t3, key_pause
    li   $t3, 0x6d        # m: music on / off
    beq  $t2, $t3, key_music
    lw   $t3, paused
    bne  $t3, $zero, input_done   # other keys do nothing while paused
    li   $t3, 0x61
    beq  $t2, $t3, key_left
    li   $t3, 0x64
    beq  $t2, $t3, key_right
    li   $t3, 0x73
    beq  $t2, $t3, key_grab
    li   $t3, 0x77
    beq  $t2, $t3, key_throw
    j    input_done
key_pause:
    la   $t4, paused
    lw   $t5, 0($t4)
    xori $t5, $t5, 1
    sw   $t5, 0($t4)
    j    input_done
key_music:
    la   $t4, music_on
    lw   $t5, 0($t4)
    xori $t5, $t5, 1
    sw   $t5, 0($t4)
    j    input_done
key_left:
    la   $t4, player_col
    lw   $t5, 0($t4)
    beq  $t5, $zero, after_action
    addi $t5, $t5, -1
    sw   $t5, 0($t4)
    j    after_action
key_right:
    la   $t4, player_col
    lw   $t5, 0($t4)
    li   $t6, 6
    beq  $t5, $t6, after_action
    addi $t5, $t5, 1
    sw   $t5, 0($t4)
    j    after_action
key_grab:
    jal  grab_bubbles
    beq  $v0, $zero, after_action
    li   $a0, 60
    li   $a1, 80
    li   $a2, 115         # wood block
    jal  play_sound
    j    after_action
key_throw:
    jal  throw_bubbles
    beq  $v0, $zero, after_action
    li   $a0, 72
    li   $a1, 80
    li   $a2, 115
    jal  play_sound
    jal  resolve          # matches, gravity, chains, score
after_action:
    jal  count_key
input_done:
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra
quit_game:
    li   $v0, 10
    syscall

##############################################################################
# Row advancement
##############################################################################

# count_key: every 10 actions push a new row down
count_key:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    la   $t0, key_count
    lw   $t1, 0($t0)
    addi $t1, $t1, 1
    li   $t2, 10
    bne  $t1, $t2, count_store
    jal  advance_rows     # resets key_count
    j    count_done
count_store:
    sw   $t1, 0($t0)
count_done:
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# tick_row_timer: push a new row down every row_interval frames
tick_row_timer:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    la   $t0, row_timer
    lw   $t1, 0($t0)
    addi $t1, $t1, 1
    sw   $t1, 0($t0)
    lw   $t2, row_interval
    blt  $t1, $t2, trt_done
    jal  advance_rows     # resets row_timer
trt_done:
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# advance_rows: shift every row down, put preview_row on top exactly as shown,
# make a new preview, then clear any run the new row completed
advance_rows:
    addi $sp, $sp, -8
    sw   $ra, 4($sp)
    sw   $s0, 0($sp)
    li   $s0, 97
shift_loop:
    li   $t1, 6
    beq  $s0, $t1, shift_done
    la   $t0, grid
    add  $t2, $t0, $s0
    addi $t3, $s0, -7
    add  $t3, $t0, $t3
    lb   $t4, 0($t3)
    sb   $t4, 0($t2)
    addi $s0, $s0, -1
    j    shift_loop
shift_done:
    li   $s0, 0
newrow_loop:
    li   $t1, 7
    beq  $s0, $t1, newrow_done
    la   $t1, preview_row
    add  $t1, $t1, $s0
    lb   $t2, 0($t1)
    la   $t1, grid
    add  $t1, $t1, $s0
    sb   $t2, 0($t1)
    addi $s0, $s0, 1
    j    newrow_loop
newrow_done:
    jal  gen_next_row
    la   $t0, key_count
    sw   $zero, 0($t0)
    la   $t0, row_timer
    sw   $zero, 0($t0)
    la   $t0, row_interval    # rows come faster over time
    lw   $t1, 0($t0)
    addi $t1, $t1, -10
    li   $t2, 360
    bge  $t1, $t2, speed_store
    move $t1, $t2
speed_store:
    sw   $t1, 0($t0)
    jal  resolve          # the new row may complete a vertical 3
    jal  check_game_over
    lw   $s0, 0($sp)
    lw   $ra, 4($sp)
    addi $sp, $sp, 8
    jr   $ra

# check_game_over: set game_over if any bubble is in row 13
check_game_over:
    la   $t0, grid
    li   $t1, 91
over_loop:
    li   $t2, 98
    beq  $t1, $t2, over_done
    add  $t3, $t0, $t1
    lb   $t4, 0($t3)
    bne  $t4, $zero, set_game_over
    addi $t1, $t1, 1
    j    over_loop
set_game_over:
    la   $t0, game_over
    li   $t1, 1
    sw   $t1, 0($t0)
over_done:
    jr   $ra

# random_colour: $a0 = colour to avoid (0 = none), returns $v0 in 1..num_colours
random_colour:
    move $t0, $a0
rc_loop:
    li   $v0, 42
    li   $a0, 0
    lw   $a1, num_colours
    syscall
    addi $a0, $a0, 1
    beq  $a0, $t0, rc_loop
    move $v0, $a0
    jr   $ra

# gen_next_row: fill next_row with random colours
gen_next_row:
    addi $sp, $sp, -8
    sw   $ra, 4($sp)
    sw   $s0, 0($sp)
    li   $s0, 0
gnr_loop:
    li   $t0, 7
    beq  $s0, $t0, gnr_done
    li   $a0, 0
    jal  random_colour
    la   $t0, preview_row
    add  $t0, $t0, $s0
    sb   $v0, 0($t0)
    addi $s0, $s0, 1
    j    gnr_loop
gnr_done:
    la   $t0, preview_dirty
    li   $t1, 1
    sw   $t1, 0($t0)
    lw   $s0, 0($sp)
    lw   $ra, 4($sp)
    addi $sp, $sp, 8
    jr   $ra

# init_grid: fill rows 0..4 with random colours, with no vertical match-3
init_grid:
    addi $sp, $sp, -8
    sw   $ra, 4($sp)
    sw   $s0, 0($sp)
    li   $s0, 0           # index = 0
init_loop:
    li   $t0, 35          # 5 rows x 7 cols
    beq  $s0, $t0, init_done
    li   $a0, 0           # nothing to avoid ...
    li   $t0, 14
    blt  $s0, $t0, init_pick
    la   $t1, grid
    add  $t1, $t1, $s0
    lb   $t2, -7($t1)     # cell above
    lb   $t3, -14($t1)    # two cells above
    bne  $t2, $t3, init_pick
    move $a0, $t2         # ... unless the two cells above match
init_pick:
    jal  random_colour
    la   $t1, grid
    add  $t1, $t1, $s0
    sb   $v0, 0($t1)      # grid[index] = colour
    addi $s0, $s0, 1
    j    init_loop
init_done:
    lw   $s0, 0($sp)      # restore $s0
    lw   $ra, 4($sp)      # restore return address
    addi $sp, $sp, 8
    jr   $ra

##############################################################################
# Grab and throw
##############################################################################

# grab_bubbles: returns $v0 = 1 if something was grabbed
grab_bubbles:
    li   $v0, 0
    la   $t0, player_col
    lw   $t1, 0($t0)
    la   $t2, grid
    li   $t3, 12
find_loop:
    bltz $t3, grab_done
    mul  $t4, $t3, 7
    add  $t4, $t4, $t1
    add  $t5, $t2, $t4
    lb   $t6, 0($t5)
    bne  $t6, $zero, found_bottom
    addi $t3, $t3, -1
    j    find_loop
found_bottom:
    la   $t7, held_colour
    lw   $t8, 0($t7)
    beq  $t8, $zero, grab_ok
    bne  $t8, $t6, grab_done
grab_ok:
    sw   $t6, 0($t7)
    li   $v0, 1
chain_loop:
    bltz $t3, grab_done
    mul  $t4, $t3, 7
    add  $t4, $t4, $t1
    add  $t5, $t2, $t4
    lb   $t9, 0($t5)
    bne  $t9, $t6, grab_done
    sb   $zero, 0($t5)
    la   $t4, held_count
    lw   $t9, 0($t4)
    addi $t9, $t9, 1
    sw   $t9, 0($t4)
    addi $t3, $t3, -1
    j    chain_loop
grab_done:
    jr   $ra

# throw_bubbles: put the held bubbles under the lowest bubble in the player's
# column. Refused if they would reach row 13. Returns $v0 = 1 if thrown.
throw_bubbles:
    li   $v0, 0
    la   $t0, held_count
    lw   $t0, 0($t0)      # $t0 = number of held bubbles
    blez $t0, throw_done  # nothing held
    la   $t1, player_col
    lw   $t1, 0($t1)      # $t1 = column
    la   $t2, grid
    li   $t3, 12          # scan upward from row 12
throw_find:
    bltz $t3, throw_found # column is empty: $t3 = -1
    mul  $t4, $t3, 7
    add  $t4, $t4, $t1
    add  $t4, $t2, $t4
    lb   $t5, 0($t4)
    bne  $t5, $zero, throw_found
    addi $t3, $t3, -1
    j    throw_find
throw_found:
    addi $t3, $t3, 1      # $t3 = first empty row below the stack
    add  $t4, $t3, $t0    # one past the last row to fill
    li   $t5, 13
    bgt  $t4, $t5, throw_done    # would reach row 13: keep holding
    la   $t5, held_colour
    lw   $t5, 0($t5)      # $t5 = colour
    move $t6, $t0         # $t6 = bubbles left to place
throw_place:
    blez $t6, throw_placed
    mul  $t4, $t3, 7
    add  $t4, $t4, $t1
    add  $t4, $t2, $t4
    sb   $t5, 0($t4)      # grid[row][col] = colour
    addi $t3, $t3, 1
    addi $t6, $t6, -1
    j    throw_place
throw_placed:
    la   $t4, held_colour
    sw   $zero, 0($t4)    # hands are empty again
    la   $t4, held_count
    sw   $zero, 0($t4)
    li   $v0, 1
throw_done:
    jr   $ra

##############################################################################
# Matching, flood fill, gravity, chains and score
##############################################################################

# resolve: repeat { find vertical runs of 3+, extend them to every connected
# bubble of the same colour, flash them, delete them, let bubbles float up }
# until nothing matches. Each round is one level of chain reaction.
resolve:
    addi $sp, $sp, -12
    sw   $ra, 8($sp)
    sw   $s0, 4($sp)
    sw   $s1, 0($sp)
    li   $s0, 0           # chain depth
rs_loop:
    jal  mark_runs
    beq  $v0, $zero, rs_done
    jal  flood_marks
    jal  count_marks
    move $s1, $v0         # bubbles cleared this round
    addi $s0, $s0, 1
    li   $t0, 10          # score += 10 * cleared * depth * difficulty
    mul  $t1, $s1, $t0
    mul  $t1, $t1, $s0
    lw   $t2, difficulty
    mul  $t1, $t1, $t2
    la   $t3, score
    lw   $t4, 0($t3)
    add  $t4, $t4, $t1
    li   $t5, 999999
    ble  $t4, $t5, rs_score
    move $t4, $t5
rs_score:
    sw   $t4, 0($t3)
    la   $t3, best_score
    lw   $t5, 0($t3)
    ble  $t4, $t5, rs_sound
    sw   $t4, 0($t3)
rs_sound:
    sll  $a0, $s0, 2      # pitch rises with chain depth
    addi $a0, $a0, 76
    li   $a1, 200
    li   $a2, 9           # glockenspiel
    jal  play_sound
    li   $s1, 6           # flash the matched bubbles 3 times
rs_flash:
    andi $t0, $s1, 1
    la   $t1, pop_flash
    sw   $t0, 0($t1)
    jal  draw_scene
    li   $a0, 4
    jal  wait_frames
    addi $s1, $s1, -1
    bgtz $s1, rs_flash
    la   $t1, pop_flash
    sw   $zero, 0($t1)
    jal  delete_marks
rs_gravity:
    jal  gravity_step     # float up one row at a time, drawn in between
    beq  $v0, $zero, rs_loop
    jal  draw_scene
    li   $a0, 3
    jal  wait_frames
    j    rs_gravity
rs_done:
    lw   $s1, 0($sp)
    lw   $s0, 4($sp)
    lw   $ra, 8($sp)
    addi $sp, $sp, 12
    jr   $ra

# mark_runs: mark every vertical run of 3+ same-coloured bubbles.
# Returns $v0 = number of cells marked.
mark_runs:
    la   $t6, grid
    la   $t7, marks
    li   $t9, 0           # cells marked
    li   $t0, 0           # column
mr_col:
    li   $t8, 7
    beq  $t0, $t8, mr_done
    li   $t1, 0           # row
mr_row:
    li   $t8, 13
    bge  $t1, $t8, mr_next_col
    mul  $t4, $t1, 7
    add  $t4, $t4, $t0
    add  $t4, $t6, $t4
    lb   $t2, 0($t4)      # colour at (row, col)
    bne  $t2, $zero, mr_run
    addi $t1, $t1, 1
    j    mr_row
mr_run:
    move $t3, $t1         # $t3 = end of the run (exclusive)
mr_len:
    li   $t8, 13
    bge  $t3, $t8, mr_check
    mul  $t4, $t3, 7
    add  $t4, $t4, $t0
    add  $t4, $t6, $t4
    lb   $t5, 0($t4)
    bne  $t5, $t2, mr_check
    addi $t3, $t3, 1
    j    mr_len
mr_check:
    sub  $t5, $t3, $t1    # run length
    li   $t8, 3
    blt  $t5, $t8, mr_skip
    add  $t9, $t9, $t5
mr_mark:
    bge  $t1, $t3, mr_row
    mul  $t4, $t1, 7
    add  $t4, $t4, $t0
    add  $t4, $t7, $t4
    li   $t5, 1
    sb   $t5, 0($t4)
    addi $t1, $t1, 1
    j    mr_mark
mr_skip:
    move $t1, $t3
    j    mr_row
mr_next_col:
    addi $t0, $t0, 1
    j    mr_col
mr_done:
    move $v0, $t9
    jr   $ra

# flood_marks: mark every bubble connected (up, down, left, right) to a
# marked bubble of the same colour. Repeats until nothing changes.
flood_marks:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)      # fm_test is called with jal
    la   $t6, grid
    la   $t7, marks
fm_pass:
    li   $t9, 0           # changed this pass
    li   $t0, 0           # row
fm_row:
    li   $t8, 13
    beq  $t0, $t8, fm_end_pass
    li   $t1, 0           # col
fm_col:
    li   $t8, 7
    beq  $t1, $t8, fm_next_row
    mul  $t2, $t0, 7
    add  $t2, $t2, $t1    # $t2 = index
    add  $t3, $t7, $t2
    lb   $t4, 0($t3)
    bne  $t4, $zero, fm_next      # already marked
    add  $t3, $t6, $t2
    lb   $t5, 0($t3)      # $t5 = colour
    beq  $t5, $zero, fm_next      # empty
    beq  $t0, $zero, fm_down      # up neighbour
    addi $a0, $t2, -7
    jal  fm_test
    bne  $v1, $zero, fm_mark
fm_down:
    li   $t8, 12
    beq  $t0, $t8, fm_left
    addi $a0, $t2, 7
    jal  fm_test
    bne  $v1, $zero, fm_mark
fm_left:
    beq  $t1, $zero, fm_right
    addi $a0, $t2, -1
    jal  fm_test
    bne  $v1, $zero, fm_mark
fm_right:
    li   $t8, 6
    beq  $t1, $t8, fm_next
    addi $a0, $t2, 1
    jal  fm_test
    beq  $v1, $zero, fm_next
fm_mark:
    add  $t3, $t7, $t2
    li   $t4, 1
    sb   $t4, 0($t3)
    li   $t9, 1
fm_next:
    addi $t1, $t1, 1
    j    fm_col
fm_next_row:
    addi $t0, $t0, 1
    j    fm_row
fm_end_pass:
    bne  $t9, $zero, fm_pass
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# fm_test: leaf helper for flood_marks. $a0 = neighbour index, $t5 = colour.
# Returns $v1 = 1 if that neighbour is marked and has the same colour.
fm_test:
    li   $v1, 0
    add  $t3, $t7, $a0
    lb   $t4, 0($t3)
    beq  $t4, $zero, fmt_done
    add  $t3, $t6, $a0
    lb   $t4, 0($t3)
    bne  $t4, $t5, fmt_done
    li   $v1, 1
fmt_done:
    jr   $ra

# count_marks: returns $v0 = number of marked cells
count_marks:
    la   $t0, marks
    li   $t1, 0
    li   $v0, 0
cm_loop:
    li   $t2, 98
    beq  $t1, $t2, cm_done
    add  $t3, $t0, $t1
    lb   $t4, 0($t3)
    add  $v0, $v0, $t4
    addi $t1, $t1, 1
    j    cm_loop
cm_done:
    jr   $ra

# delete_marks: empty every marked cell and clear the marks
delete_marks:
    la   $t0, marks
    la   $t5, grid
    li   $t1, 0
dm_loop:
    li   $t2, 98
    beq  $t1, $t2, dm_done
    add  $t3, $t0, $t1
    lb   $t4, 0($t3)
    beq  $t4, $zero, dm_next
    sb   $zero, 0($t3)
    add  $t3, $t5, $t1
    sb   $zero, 0($t3)
dm_next:
    addi $t1, $t1, 1
    j    dm_loop
dm_done:
    jr   $ra

# gravity_step: every bubble with an empty cell above it moves up one row.
# Returns $v0 = 1 if anything moved.
gravity_step:
    la   $t6, grid
    li   $v0, 0
    li   $t0, 0           # col
gs_col:
    li   $t8, 7
    beq  $t0, $t8, gs_done
    li   $t1, 1           # row
gs_row:
    li   $t8, 13
    beq  $t1, $t8, gs_next_col
    mul  $t2, $t1, 7
    add  $t2, $t2, $t0
    add  $t2, $t6, $t2    # address of (row, col)
    lb   $t3, 0($t2)
    beq  $t3, $zero, gs_next
    lb   $t4, -7($t2)     # cell above
    bne  $t4, $zero, gs_next
    sb   $t3, -7($t2)     # move up
    sb   $zero, 0($t2)
    li   $v0, 1
gs_next:
    addi $t1, $t1, 1
    j    gs_row
gs_next_col:
    addi $t0, $t0, 1
    j    gs_col
gs_done:
    jr   $ra

##############################################################################
# Drawing
##############################################################################

# draw_unit: $a0 = x, $a1 = y, $a2 = colour
draw_unit:
    lw   $t0, ADDR_DSPL   # $t0 = base address for display
    sll  $t1, $a1, 8      # $t1 = y * 256 (64 units per row, 4 bytes each)
    sll  $t2, $a0, 2      # $t2 = x * 4
    add  $t0, $t0, $t1
    add  $t0, $t0, $t2    # $t0 = address of unit (x, y)
    sw   $a2, 0($t0)      # paint the unit
    jr   $ra

# draw_rect: $a0 = x, $a1 = y, $a2 = width (units), $a3 = height (units)
# $t9 = colour. Uses only $t0..$t4 and $a3.
draw_rect:
    lw   $t0, ADDR_DSPL
    sll  $t1, $a1, 8      # y * 256
    sll  $t2, $a0, 2      # x * 4
    add  $t0, $t0, $t1
    add  $t0, $t0, $t2    # $t0 = address of top-left unit
row_loop:
    blez $a3, rect_done   # no rows left: done
    move $t3, $t0         # $t3 = address of current unit in this row
    move $t4, $a2         # $t4 = columns left in this row
col_loop:
    blez $t4, next_row    # no columns left: go to next row
    sw   $t9, 0($t3)      # paint unit
    addi $t3, $t3, 4      # move right one unit
    addi $t4, $t4, -1
    j    col_loop
next_row:
    addi $t0, $t0, 256    # move down one row
    addi $a3, $a3, -1
    j    row_loop
rect_done:
    jr   $ra

# clear_screen: fill the whole 64x64 display with black
clear_screen:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)      # save return address
    li   $a0, 0           # x = 0
    li   $a1, 0           # y = 0
    li   $a2, 64          # width = 64 units
    li   $a3, 64          # height = 64 units
    li   $t9, 0x1a0633    # colour = background
    jal  draw_rect
    lw   $ra, 0($sp)      # restore return address
    addi $sp, $sp, 4
    jr   $ra

# draw_walls: grey frame around the playing field
draw_walls:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)      # save return address
    li   $t9, 0xff71ce    # colour = neon pink
    li   $a0, 5           # left wall: x = 5
    li   $a1, 3           # y = 3
    li   $a2, 1           # width = 1
    li   $a3, 58          # height = 58
    jal  draw_rect
    li   $a0, 34          # right wall: x = 34
    li   $a1, 3
    li   $a2, 1
    li   $a3, 58
    jal  draw_rect
    li   $a0, 5           # top wall: x = 5
    li   $a1, 3           # y = 3
    li   $a2, 30          # width = 30
    li   $a3, 1           # height = 1
    jal  draw_rect
    li   $a0, 5           # bottom wall: x = 5
    li   $a1, 60          # y = 60
    li   $a2, 30          # width = 30
    li   $a3, 1           # height = 1
    jal  draw_rect
    lw   $ra, 0($sp)      # restore return address
    addi $sp, $sp, 4
    jr   $ra

# draw_cell: $a0 = row, $a1 = col
# Each cell gets a one-byte "key" for what it should show:
#   1..5 = bubble colour (+8 while it flashes white), 0 = empty,
#   0x10 = aim-line cell with the dot off, 0x30 = dot on, 0x80 = covered by the
#   player or the held bubbles (draw_player / draw_held paint those).
# The cell is drawn only if its key differs from cell_cache, so a frame only
# touches the cells that changed. Every pixel that is drawn gets its final
# colour directly (never black first), so nothing flickers.
draw_cell:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    mul  $v1, $a0, 7
    add  $v1, $v1, $a1    # $v1 = index into grid
    sll  $t5, $a1, 2
    addi $t5, $t5, 6      # x = 6 + col*4
    sll  $t6, $a0, 2
    addi $t6, $t6, 4      # y = 4 + row*4
    li   $t8, 0           # 1 = aim-line cell
    lw   $t0, player_col
    bne  $a1, $t0, cell_key
    li   $t7, 0x80        # covered ...
    li   $t1, 13
    beq  $a0, $t1, cell_check     # ... by the player
    lw   $t1, held_count
    li   $t2, 12
    sub  $t2, $t2, $t1    # held bubbles occupy rows 13-held_count .. 12
    bgt  $a0, $t2, cell_check     # ... by a held bubble
    li   $t8, 1
cell_key:
    la   $t1, grid
    add  $t1, $t1, $v1
    lb   $t7, 0($t1)      # colour index
    beq  $t7, $zero, cell_key_empty
    lw   $t1, pop_flash   # matched bubbles flash white
    beq  $t1, $zero, cell_check
    la   $t1, marks
    add  $t1, $t1, $v1
    lb   $t1, 0($t1)
    beq  $t1, $zero, cell_check
    ori  $t7, $t7, 8
    j    cell_check
cell_key_empty:
    beq  $t8, $zero, cell_check   # plain empty cell: key 0
    li   $t7, 0x10
    lw   $t0, frame_count # dot on for 16 frames, off for 16
    srl  $t0, $t0, 4
    andi $t0, $t0, 1
    beq  $t0, $zero, cell_check
    li   $t7, 0x30
cell_check:
    la   $t1, cell_cache
    add  $t1, $t1, $v1
    lbu  $t2, 0($t1)
    beq  $t2, $t7, cell_done      # unchanged: nothing to draw
    sb   $t7, 0($t1)
    li   $t0, 0x80
    beq  $t7, $t0, cell_done      # covered
    andi $t0, $t7, 7
    bne  $t0, $zero, cell_bubble
    li   $t9, 0x1a0633
    andi $t0, $t7, 0x10
    bne  $t0, $zero, cell_aim
    move $a0, $t5         # empty cell: whole 4x4 block black
    move $a1, $t6
    li   $a2, 4
    li   $a3, 4
    jal  draw_rect
    j    cell_done
cell_aim:
    move $a0, $t5         # black around the dot at (x+1, y+1)
    move $a1, $t6
    li   $a2, 4
    li   $a3, 1
    jal  draw_rect
    move $a0, $t5
    addi $a1, $t6, 1
    li   $a2, 1
    li   $a3, 1
    jal  draw_rect
    addi $a0, $t5, 2
    addi $a1, $t6, 1
    li   $a2, 2
    li   $a3, 1
    jal  draw_rect
    move $a0, $t5
    addi $a1, $t6, 2
    li   $a2, 4
    li   $a3, 2
    jal  draw_rect
    li   $a2, 0x1a0633
    andi $t0, $t7, 0x20
    beq  $t0, $zero, cell_dot
    li   $a2, 0xc9a6ff
cell_dot:
    addi $a0, $t5, 1
    addi $a1, $t6, 1
    jal  draw_unit
    j    cell_done
cell_bubble:
    sll  $t1, $t0, 2      # colour index * 4
    la   $t2, palette
    add  $t2, $t2, $t1
    lw   $t9, 0($t2)      # $t9 = colour from palette
    andi $t0, $t7, 8
    beq  $t0, $zero, cell_fill
    li   $t9, 0xffffff    # flashing
cell_fill:
    move $a0, $t5         # 3x3 bubble
    move $a1, $t6
    li   $a2, 3
    li   $a3, 3
    jal  draw_rect
    li   $t9, 0x1a0633    # gap: right column (1x4)
    addi $a0, $t5, 3
    move $a1, $t6
    li   $a2, 1
    li   $a3, 4
    jal  draw_rect
    move $a0, $t5         # black gap: bottom row (3x1)
    addi $a1, $t6, 3
    li   $a2, 3
    li   $a3, 1
    jal  draw_rect
cell_done:
    lw   $ra, 0($sp)      # restore return address
    addi $sp, $sp, 4
    jr   $ra

# draw_grid: draw all 14 rows x 7 columns
draw_grid:
    addi $sp, $sp, -12
    sw   $ra, 8($sp)      # save return address
    sw   $s0, 4($sp)      # save $s0 (row counter)
    sw   $s1, 0($sp)      # save $s1 (col counter)
    li   $s0, 0           # row = 0
row_loop_grid:
    li   $t0, 14
    beq  $s0, $t0, grid_done
    li   $s1, 0           # col = 0
col_loop_grid:
    li   $t0, 7
    beq  $s1, $t0, col_done
    move $a0, $s0         # row
    move $a1, $s1         # col
    jal  draw_cell
    addi $s1, $s1, 1
    j    col_loop_grid
col_done:
    addi $s0, $s0, 1
    j    row_loop_grid
grid_done:
    lw   $s1, 0($sp)      # restore $s1
    lw   $s0, 4($sp)      # restore $s0
    lw   $ra, 8($sp)      # restore return address
    addi $sp, $sp, 12
    jr   $ra

# draw_held: held bubbles in the player's column, from row 12 upward
draw_held:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    la   $t0, held_count
    lw   $t5, 0($t0)
    blez $t5, held_done
    la   $t0, held_colour
    lw   $t1, 0($t0)
    sll  $t2, $t1, 2
    la   $t3, palette
    add  $t3, $t3, $t2
    lw   $t9, 0($t3)
    la   $t0, player_col
    lw   $t1, 0($t0)
    sll  $t6, $t1, 2
    addi $t6, $t6, 6
    li   $t7, 12
held_loop:
    blez $t5, held_done
    bltz $t7, held_done
    sll  $t8, $t7, 2
    addi $t8, $t8, 4
    move $a0, $t6
    move $a1, $t8
    li   $a2, 3
    li   $a3, 3
    jal  draw_rect
    addi $t7, $t7, -1
    addi $t5, $t5, -1
    j    held_loop
held_done:
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# draw_player: draw the player on row 13 at column player_col
draw_player:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)      # save return address
    la   $t0, player_col
    lw   $t1, 0($t0)      # $t1 = player column
    sll  $t2, $t1, 2      # col * 4
    addi $a0, $t2, 6      # x = 6 + col*4
    li   $a1, 56          # y = 4 + 13*4 = 56 (bottom row)
    la   $a2, player_sprite
    li   $a3, 4
    li   $t7, 4
    jal  draw_sprite
    lw   $ra, 0($sp)      # restore return address
    addi $sp, $sp, 4
    jr   $ra

# draw_sprite: $a0 = x, $a1 = y, $a2 = sprite bytes, $a3 = width, $t7 = height
draw_sprite:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    move $t3, $a0
    move $t4, $a1
    move $t5, $a2
    move $t8, $a3
sprite_row_loop:
    blez $t7, sprite_done
    move $t9, $t3
    move $t6, $t8
sprite_col_loop:
    blez $t6, sprite_next_row
    lb   $t0, 0($t5)
    beq  $t0, $zero, sprite_skip
    sll  $t1, $t0, 2
    la   $t2, player_palette
    add  $t2, $t2, $t1
    lw   $a2, 0($t2)
    move $a0, $t9
    move $a1, $t4
    jal  draw_unit
sprite_skip:
    addi $t5, $t5, 1
    addi $t9, $t9, 1
    addi $t6, $t6, -1
    j    sprite_col_loop
sprite_next_row:
    addi $t4, $t4, 1
    addi $t7, $t7, -1
    j    sprite_row_loop
sprite_done:
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# draw_char: $a0 = x, $a1 = y, $a2 = ASCII ('0'-'9', 'A'-'Z' or space), $a3 = colour
# Draws all 15 units of the 3x5 glyph (background black), so it can be
# redrawn every frame without flicker.
draw_char:
    addi $sp, $sp, -24
    sw   $ra, 20($sp)
    sw   $s0, 16($sp)
    sw   $s1, 12($sp)
    sw   $s2, 8($sp)
    sw   $s3, 4($sp)
    sw   $s4, 0($sp)
    move $s0, $a0
    move $s1, $a1
    move $s3, $a3
    li   $s2, 0           # space: empty glyph
    li   $t0, 32
    beq  $a2, $t0, dc_have
    li   $t0, 65          # 'A'
    blt  $a2, $t0, dc_digit
    addi $t1, $a2, -55    # 'A' -> 10
    j    dc_lookup
dc_digit:
    addi $t1, $a2, -48    # '0' -> 0
dc_lookup:
    sll  $t1, $t1, 2
    la   $t2, font
    add  $t2, $t2, $t1
    lw   $s2, 0($t2)
dc_have:
    li   $s4, 0           # unit index 0..14
dc_loop:
    li   $t0, 15
    beq  $s4, $t0, dc_done
    li   $t0, 14
    sub  $t0, $t0, $s4
    srlv $t1, $s2, $t0
    andi $t1, $t1, 1
    li   $a2, 0x1a0633
    beq  $t1, $zero, dc_px
    move $a2, $s3
dc_px:
    li   $t2, 3
    div  $s4, $t2
    mflo $t3              # row = index / 3
    mfhi $t4              # col = index % 3
    add  $a0, $s0, $t4
    add  $a1, $s1, $t3
    jal  draw_unit
    addi $s4, $s4, 1
    j    dc_loop
dc_done:
    lw   $s4, 0($sp)
    lw   $s3, 4($sp)
    lw   $s2, 8($sp)
    lw   $s1, 12($sp)
    lw   $s0, 16($sp)
    lw   $ra, 20($sp)
    addi $sp, $sp, 24
    jr   $ra

# draw_text: $a0 = x, $a1 = y, $a2 = address of a 0-terminated string, $a3 = colour
draw_text:
    addi $sp, $sp, -20
    sw   $ra, 16($sp)
    sw   $s0, 12($sp)
    sw   $s1, 8($sp)
    sw   $s2, 4($sp)
    sw   $s3, 0($sp)
    move $s0, $a0
    move $s1, $a1
    move $s2, $a2
    move $s3, $a3
dt_loop:
    lb   $t0, 0($s2)
    beq  $t0, $zero, dt_done
    move $a0, $s0
    move $a1, $s1
    move $a2, $t0
    move $a3, $s3
    jal  draw_char
    addi $s0, $s0, 4      # 3 units + 1 space
    addi $s2, $s2, 1
    j    dt_loop
dt_done:
    lw   $s3, 0($sp)
    lw   $s2, 4($sp)
    lw   $s1, 8($sp)
    lw   $s0, 12($sp)
    lw   $ra, 16($sp)
    addi $sp, $sp, 20
    jr   $ra

# draw_number: $a0 = x, $a1 = y, $a2 = value (0..999999), $a3 = colour. 6 digits.
draw_number:
    addi $sp, $sp, -24
    sw   $ra, 20($sp)
    sw   $s0, 16($sp)
    sw   $s1, 12($sp)
    sw   $s2, 8($sp)
    sw   $s3, 4($sp)
    sw   $s4, 0($sp)
    move $s0, $a0
    move $s1, $a1
    move $s2, $a2
    move $s3, $a3
    li   $s4, 5           # rightmost digit first
dn_loop:
    bltz $s4, dn_done
    li   $t0, 10
    div  $s2, $t0
    mflo $s2              # value / 10
    mfhi $t1              # value % 10
    sll  $t2, $s4, 2
    add  $a0, $s0, $t2
    move $a1, $s1
    addi $a2, $t1, 48
    move $a3, $s3
    jal  draw_char
    addi $s4, $s4, -1
    j    dn_loop
dn_done:
    lw   $s4, 0($sp)
    lw   $s3, 4($sp)
    lw   $s2, 8($sp)
    lw   $s1, 12($sp)
    lw   $s0, 16($sp)
    lw   $ra, 20($sp)
    addi $sp, $sp, 24
    jr   $ra

# draw_panel_static: labels on the right, drawn once per game
draw_panel_static:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)
    li   $a0, 38
    li   $a1, 4
    la   $a2, s_next
    li   $a3, 0x2de2ff
    jal  draw_text
    li   $a0, 38
    li   $a1, 18
    la   $a2, s_score
    li   $a3, 0xff71ce
    jal  draw_text
    li   $a0, 38
    li   $a1, 32
    la   $a2, s_best
    li   $a3, 0xff71ce
    jal  draw_text
    lw   $t0, difficulty  # difficulty name
    la   $a2, s_lv1
    li   $a3, 0x39ff14
    li   $t1, 2
    bne  $t0, $t1, dps_not2
    la   $a2, s_lv2
    li   $a3, 0xffe14d
dps_not2:
    li   $t1, 3
    bne  $t0, $t1, dps_name
    la   $a2, s_lv3
    li   $a3, 0xff2e63
dps_name:
    li   $a0, 38
    li   $a1, 46
    jal  draw_text
    lw   $ra, 0($sp)
    addi $sp, $sp, 4
    jr   $ra

# draw_panel: next-row preview, score, best and the pause message.
# Each part is redrawn only when its value changed since it was last drawn.
draw_panel:
    addi $sp, $sp, -8
    sw   $ra, 4($sp)
    sw   $s0, 0($sp)
    lw   $t0, preview_dirty
    beq  $t0, $zero, dp_score
    la   $t0, preview_dirty
    sw   $zero, 0($t0)
    li   $s0, 0
dp_preview:
    li   $t0, 7
    beq  $s0, $t0, dp_score
    la   $t0, preview_row
    add  $t0, $t0, $s0
    lb   $t1, 0($t0)
    sll  $t1, $t1, 2
    la   $t2, palette
    add  $t2, $t2, $t1
    lw   $t9, 0($t2)
    li   $t0, 3           # 2x2 bubbles, 3 units apart
    mul  $a0, $s0, $t0
    addi $a0, $a0, 38
    li   $a1, 11
    li   $a2, 2
    li   $a3, 2
    jal  draw_rect
    addi $s0, $s0, 1
    j    dp_preview
dp_score:
    lw   $a2, score
    lw   $t0, last_score
    beq  $a2, $t0, dp_best
    la   $t0, last_score
    sw   $a2, 0($t0)
    li   $a0, 38
    li   $a1, 25
    li   $a3, 0xffe14d
    jal  draw_number
dp_best:
    lw   $a2, best_score
    lw   $t0, last_best
    beq  $a2, $t0, dp_pause
    la   $t0, last_best
    sw   $a2, 0($t0)
    li   $a0, 38
    li   $a1, 39
    li   $a3, 0x2de2ff
    jal  draw_number
dp_pause:
    lw   $t1, paused
    lw   $t0, last_paused
    beq  $t1, $t0, dp_done
    la   $t0, last_paused
    sw   $t1, 0($t0)
    la   $a2, s_blank
    beq  $t1, $zero, dp_pause_text
    la   $a2, s_paused
dp_pause_text:
    li   $a0, 38
    li   $a1, 54
    li   $a3, 0xffffff
    jal  draw_text
dp_done:
    lw   $s0, 0($sp)
    lw   $ra, 4($sp)
    addi $sp, $sp, 8
    jr   $ra

# draw_scene: redraw the scene without clearing the background
draw_scene:
    addi $sp, $sp, -4
    sw   $ra, 0($sp)      # save return address
    jal  draw_grid
    jal  draw_held
    jal  draw_player
    jal  draw_panel
    lw   $ra, 0($sp)      # restore return address
    addi $sp, $sp, 4
    jr   $ra
