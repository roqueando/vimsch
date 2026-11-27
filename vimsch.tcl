#!/usr/bin/env wish
# vimsch: editor de esquemático com modos estilo vim e ligações com mouse
# uso: wish vimsch.tcl [arquivo.vsch]

set here [file dirname [file normalize [info script]]]
foreach f {model geom nets ops editor netlist symedit devmodels gen directives spice plot render} {
    source [file join $here lib $f.tcl]
}

if {[llength $argv]} { set ::FILE [lindex $argv 0] }

vs::load_user_library

proc after_event {} {
    wm title . "vimsch $::VERSION - [vs::screen_title]"
    vs::redraw
    if {$::QUIT} { exit }
}

proc on_key {k a} {
    vs::key_event $k $a
    after_event
}

proc on_motion {x y} {
    vs::mouse_move $x $y
    after_event
}

proc on_press {x y} {
    vs::mouse_press $x $y
    after_event
}

proc on_drag {x y} {
    vs::mouse_drag $x $y
    after_event
}

proc on_release {} {
    vs::mouse_release
    after_event
}

proc on_wheel {dir x y} {
    vs::mouse_move $x $y
    vs::wheel_event $dir
    after_event
}

proc on_pan_start {x y} {
    vs::mouse_pan_start $x $y
    after_event
}

proc on_pan_drag {x y} {
    vs::mouse_pan_drag $x $y
    after_event
}

proc on_pan_end {} {
    vs::mouse_pan_end
    after_event
}

proc on_press_b {x y} {
    vs::mouse_b_press $x $y
    after_event
}

proc on_resize {w h} {
    vs::resize_view $w $h
    after_event
}

proc on_sim_state {args} {
    if {[catch {after_event} err]} { set ::MSG "erro no desenho: $err" }
}
trace add variable ::SIMBUSY write on_sim_state
wm title . "vimsch"
canvas .c -width $::CW -height $::CH -background #1e1e2e -highlightthickness 0
label .s -textvariable ::STATUS -anchor w -font TkFixedFont -background #181825 -foreground #cdd6f4
pack .c -fill both -expand 1
pack .s -fill x

bind . <Key> {on_key %K %A}
bind .c <Motion> {on_motion %x %y}
bind .c <Configure> {on_resize %w %h}
bind .c <ButtonPress-1> {on_press %x %y}
bind .c <B1-Motion> {on_drag %x %y}
bind .c <ButtonRelease-1> {on_release}
bind .c <Button-3> {on_press_b %x %y}
bind .c <ButtonPress-2> {on_pan_start %x %y}
bind .c <B2-Motion> {on_pan_drag %x %y}
bind .c <ButtonRelease-2> {on_pan_end}
bind .c <Button-4> {on_wheel 1 %x %y}
bind .c <Button-5> {on_wheel -1 %x %y}
bind .c <MouseWheel> {on_wheel [expr {%D > 0 ? 1 : -1}] %x %y}
focus .c

if {[file exists $::FILE]} { set ::MSG [vs::load_doc $::FILE] }
after_event
