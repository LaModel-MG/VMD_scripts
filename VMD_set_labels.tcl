#===============================================================================
# VMD Atom Labeling Script v2.3
# Labels: Element Symbol + Index (e.g., C0, H5, O12)
# Features: Customizable size, thickness, color, XYZ offset
#           Selective label removal by element, name, or selection
#===============================================================================

# Global variable to track labels
array set label_registry {}

proc label_all_atoms {args} {
    global label_registry
    
    # Default parameters
    set molid "top"
    set size 1.0
    set thickness 1.0
    set color "white"
    set xoffset 0.0
    set yoffset 0.0
    set zoffset 0.5
    
    # Parse arguments
    foreach {opt val} $args {
        switch -- $opt {
            -mol       { set molid $val }
            -size      { set size $val }
            -thickness { set thickness $val }
            -color     { set color $val }
            -xoffset   { set xoffset $val }
            -yoffset   { set yoffset $val }
            -zoffset   { set zoffset $val }
            -offset    { 
                set xoffset [lindex $val 0]
                set yoffset [lindex $val 1]
                set zoffset [lindex $val 2]
            }
        }
    }
    
    # Resolve "top" to actual molid
    if {$molid eq "top"} {
        set molid [molinfo top]
    }
    
    # Check if molecule exists
    if {$molid == -1} {
        puts "Error: No molecule loaded!"
        return
    }
    
    # Get atom data
    set sel [atomselect $molid "all"]
    set indices [$sel get index]
    set elements [$sel get element]
    set names [$sel get name]
    set coords [$sel get {x y z}]
    set numatoms [llength $indices]
    
    puts "Adding labels to $numatoms atoms in molecule $molid..."
    
    # Set color before the loop
    graphics $molid color $color
    
    # Add graphics-based text labels for each atom
    foreach idx $indices elem $elements aname $names coord $coords {
        # Apply offsets to coordinates
        set x [expr {[lindex $coord 0] + $xoffset}]
        set y [expr {[lindex $coord 1] + $yoffset}]
        set z [expr {[lindex $coord 2] + $zoffset}]
        
        # Create label text: Element + Index
        set labeltext "${elem}${idx}"
        
        # Add as graphics text and store the graphics ID
        set gid [graphics $molid text "$x $y $z" "$labeltext" size $size thickness $thickness]
        
        # Store in registry: key = "molid:index", value = {gid element name}
        set label_registry(${molid}:${idx}) [list $gid $elem $aname]
    }
    
    $sel delete
    
    puts "================================================"
    puts "Successfully added $numatoms atom labels!"
    puts "Format: Element + Index (e.g., C0, H5, O12)"
    puts "Color: $color | Size: $size | Thickness: $thickness"
    puts "Offset: X=$xoffset Y=$yoffset Z=$zoffset"
    puts "================================================"
}

#-------------------------------------------------------------------------------
# Label only selected atoms
#-------------------------------------------------------------------------------
proc label_selection {seltext args} {
    global label_registry
    
    set molid "top"
    set size 1.0
    set thickness 1.0
    set color "white"
    set xoffset 0.0
    set yoffset 0.0
    set zoffset 0.5
    
    foreach {opt val} $args {
        switch -- $opt {
            -mol       { set molid $val }
            -size      { set size $val }
            -thickness { set thickness $val }
            -color     { set color $val }
            -xoffset   { set xoffset $val }
            -yoffset   { set yoffset $val }
            -zoffset   { set zoffset $val }
            -offset    {
                set xoffset [lindex $val 0]
                set yoffset [lindex $val 1]
                set zoffset [lindex $val 2]
            }
        }
    }
    
    if {$molid eq "top"} {
        set molid [molinfo top]
    }
    
    if {$molid == -1} {
        puts "Error: No molecule loaded!"
        return
    }
    
    set sel [atomselect $molid $seltext]
    set indices [$sel get index]
    set elements [$sel get element]
    set names [$sel get name]
    set coords [$sel get {x y z}]
    
    # Set color before the loop
    graphics $molid color $color
    
    set count 0
    foreach idx $indices elem $elements aname $names coord $coords {
        set x [expr {[lindex $coord 0] + $xoffset}]
        set y [expr {[lindex $coord 1] + $yoffset}]
        set z [expr {[lindex $coord 2] + $zoffset}]
        
        set labeltext "${elem}${idx}"
        
        set gid [graphics $molid text "$x $y $z" "$labeltext" size $size thickness $thickness]
        
        # Store in registry
        set label_registry(${molid}:${idx}) [list $gid $elem $aname]
        incr count
    }
    
    $sel delete
    
    puts "================================================"
    puts "Labeled $count atoms matching: '$seltext'"
    puts "Color: $color | Size: $size | Thickness: $thickness"
    puts "Offset: X=$xoffset Y=$yoffset Z=$zoffset"
    puts "================================================"
}

#-------------------------------------------------------------------------------
# Remove labels by selection (element, name, index, or any VMD selection)
#-------------------------------------------------------------------------------
proc remove_labels {seltext {molid "top"}} {
    global label_registry
    
    if {$molid eq "top"} {
        set molid [molinfo top]
    }
    
    if {$molid == -1} {
        puts "Error: No molecule loaded!"
        return
    }
    
    # Get atoms matching selection
    set sel [atomselect $molid $seltext]
    set indices [$sel get index]
    $sel delete
    
    set count 0
    foreach idx $indices {
        set key "${molid}:${idx}"
        if {[info exists label_registry($key)]} {
            set gid [lindex $label_registry($key) 0]
            graphics $molid delete $gid
            unset label_registry($key)
            incr count
        }
    }
    
    puts "Removed $count labels matching: '$seltext'"
}

#-------------------------------------------------------------------------------
# Remove label by element symbol
#-------------------------------------------------------------------------------
proc remove_labels_by_element {element {molid "top"}} {
    remove_labels "element $element" $molid
}

#-------------------------------------------------------------------------------
# Remove label by atom name
#-------------------------------------------------------------------------------
proc remove_labels_by_name {atomname {molid "top"}} {
    remove_labels "name $atomname" $molid
}

#-------------------------------------------------------------------------------
# Remove label by atom index
#-------------------------------------------------------------------------------
proc remove_labels_by_index {index {molid "top"}} {
    remove_labels "index $index" $molid
}

#-------------------------------------------------------------------------------
# Remove labels for multiple indices
#-------------------------------------------------------------------------------
proc remove_labels_by_indices {indexlist {molid "top"}} {
    global label_registry
    
    if {$molid eq "top"} {
        set molid [molinfo top]
    }
    
    set count 0
    foreach idx $indexlist {
        set key "${molid}:${idx}"
        if {[info exists label_registry($key)]} {
            set gid [lindex $label_registry($key) 0]
            graphics $molid delete $gid
            unset label_registry($key)
            incr count
        }
    }
    
    puts "Removed $count labels for indices: $indexlist"
}

#-------------------------------------------------------------------------------
# Remove all graphics labels
#-------------------------------------------------------------------------------
proc remove_all_labels {{molid "top"}} {
    global label_registry
    
    if {$molid eq "top"} {
        set molid [molinfo top]
    }
    
    if {$molid == -1} {
        puts "Error: No molecule loaded!"
        return
    }
    
    graphics $molid delete all
    
    # Clear registry for this molecule
    foreach key [array names label_registry "${molid}:*"] {
        unset label_registry($key)
    }
    
    puts "Removed all graphics labels from molecule $molid"
}

#-------------------------------------------------------------------------------
# List current labels
#-------------------------------------------------------------------------------
proc list_labels {{molid "top"}} {
    global label_registry
    
    if {$molid eq "top"} {
        set molid [molinfo top]
    }
    
    puts ""
    puts "================================================"
    puts "Current Labels for Molecule $molid:"
    puts "================================================"
    puts [format "%-8s %-8s %-8s %-8s" "Index" "Element" "Name" "GraphicsID"]
    puts "------------------------------------------------"
    
    set count 0
    foreach key [lsort -dictionary [array names label_registry "${molid}:*"]] {
        set idx [lindex [split $key ":"] 1]
        set gid [lindex $label_registry($key) 0]
        set elem [lindex $label_registry($key) 1]
        set aname [lindex $label_registry($key) 2]
        puts [format "%-8s %-8s %-8s %-8s" $idx $elem $aname $gid]
        incr count
    }
    
    puts "------------------------------------------------"
    puts "Total: $count labels"
    puts "================================================"
}

#-------------------------------------------------------------------------------
# Quick labeling with presets
#-------------------------------------------------------------------------------
proc label_preset_apply {style {molid "top"}} {
    if {$molid eq "top"} {
        set molid [molinfo top]
    }
    
    # First remove existing labels
    remove_all_labels $molid
    
    switch -- $style {
        "bold-white" {
            label_all_atoms -mol $molid -size 1.2 -thickness 2.0 -color white
        }
        "bold-yellow" {
            label_all_atoms -mol $molid -size 1.2 -thickness 2.0 -color yellow
        }
        "bold-green" {
            label_all_atoms -mol $molid -size 1.2 -thickness 2.0 -color green
        }
        "bold-cyan" {
            label_all_atoms -mol $molid -size 1.2 -thickness 2.0 -color cyan
        }
        "bold-red" {
            label_all_atoms -mol $molid -size 1.2 -thickness 2.0 -color red
        }
        "bold-orange" {
            label_all_atoms -mol $molid -size 1.2 -thickness 2.0 -color orange
        }
        "normal" {
            label_all_atoms -mol $molid -size 1.0 -thickness 1.0 -color white
        }
        "small" {
            label_all_atoms -mol $molid -size 0.7 -thickness 1.0 -color white
        }
        "large" {
            label_all_atoms -mol $molid -size 1.5 -thickness 1.5 -color white
        }
        "large-orange" {
            label_all_atoms -mol $molid -size 1.5 -thickness 2.0 -color orange
        }
        default {
            puts "Unknown preset. Available presets:"
            puts "  bold-white, bold-yellow, bold-green, bold-cyan"
            puts "  bold-red, bold-orange, normal, small, large, large-orange"
        }
    }
}

#-------------------------------------------------------------------------------
# List available colors
#-------------------------------------------------------------------------------
proc list_label_colors {} {
    puts ""
    puts "================================================"
    puts "Available VMD Colors for Labels:"
    puts "================================================"
    puts ""
    puts "Named Colors:"
    puts "  blue, red, gray, orange, yellow, tan, silver, green"
    puts "  white, pink, cyan, purple, lime, mauve, ochre, iceblue"
    puts "  black, yellow2, yellow3, green2, green3, cyan2, cyan3"
    puts "  blue2, blue3, violet, violet2, magenta, magenta2"
    puts "  red2, red3, orange2, orange3"
    puts ""
    puts "Or use color ID numbers: 0-32"
    puts "================================================"
}

#-------------------------------------------------------------------------------
# Help function
#-------------------------------------------------------------------------------
proc label_help {} {
    puts ""
    puts "================================================"
    puts "  VMD ATOM LABELING SCRIPT v2.3 - HELP"
    puts "================================================"
    puts ""
    puts "ADDING LABELS:"
    puts ""
    puts "  label_all_atoms ?options?"
    puts "    Add labels (Element+Index) to all atoms"
    puts ""
    puts "  label_selection \"selection\" ?options?"
    puts "    Label only atoms matching selection"
    puts ""
    puts "OPTIONS:"
    puts "  -mol <molid>       : Molecule ID (default: top)"
    puts "  -size <value>      : Font size (default: 1.0)"
    puts "  -thickness <value> : Bold effect (default: 1.0)"
    puts "  -color <color>     : Label color (default: white)"
    puts "  -xoffset <value>   : X offset from atom (default: 0.0)"
    puts "  -yoffset <value>   : Y offset from atom (default: 0.0)"
    puts "  -zoffset <value>   : Z offset from atom (default: 0.5)"
    puts "  -offset {x y z}    : Set all offsets at once"
    puts ""
    puts "REMOVING LABELS:"
    puts ""
    puts "  remove_labels \"selection\" ?molid?"
    puts "    Remove labels matching any VMD selection"
    puts ""
    puts "  remove_labels_by_element <element> ?molid?"
    puts "    Remove labels for specific element (C, H, O, N, etc.)"
    puts ""
    puts "  remove_labels_by_name <atomname> ?molid?"
    puts "    Remove labels for specific atom name (CA, CB, etc.)"
    puts ""
    puts "  remove_labels_by_index <index> ?molid?"
    puts "    Remove label for specific atom index"
    puts ""
    puts "  remove_labels_by_indices {index1 index2 ...} ?molid?"
    puts "    Remove labels for multiple indices"
    puts ""
    puts "  remove_all_labels ?molid?"
    puts "    Remove ALL labels from molecule"
    puts ""
    puts "UTILITIES:"
    puts ""
    puts "  list_labels ?molid?"
    puts "    Show all current labels"
    puts ""
    puts "  label_preset_apply <style> ?molid?"
    puts "    Presets: bold-white, bold-yellow, bold-green,"
    puts "             bold-cyan, bold-red, bold-orange,"
    puts "             normal, small, large, large-orange"
    puts ""
    puts "  list_label_colors"
    puts "    Show all available colors"
    puts ""
    puts "================================================"
    puts "EXAMPLES:"
    puts "================================================"
    puts ""
    puts "  # Add labels"
    puts "  label_all_atoms -color yellow"
    puts "  label_selection \"name CA\" -color green"
    puts ""
    puts "  # Remove by element"
    puts "  remove_labels_by_element H"
    puts "  remove_labels_by_element C"
    puts ""
    puts "  # Remove by atom name"
    puts "  remove_labels_by_name CA"
    puts "  remove_labels_by_name CB"
    puts ""
    puts "  # Remove by index"
    puts "  remove_labels_by_index 42"
    puts "  remove_labels_by_indices {0 1 2 5 10}"
    puts ""
    puts "  # Remove by any VMD selection"
    puts "  remove_labels \"element H and within 3 of element O\""
    puts "  remove_labels \"resname ALA\""
    puts "  remove_labels \"backbone\""
    puts ""
    puts "  # List current labels"
    puts "  list_labels"
    puts ""
    puts "================================================"
}

#===============================================================================
# INITIALIZATION
#===============================================================================
puts ""
puts "================================================"
puts " VMD Atom Labeling Script v2.3 Loaded!"
puts "================================================"
puts " Labels display: Element + Index (e.g., C0, H5)"
puts ""
puts " Quick start:"
puts "   label_all_atoms -color yellow"
puts "   remove_labels_by_element H"
puts ""
puts " Type 'label_help' for full instructions"
puts "================================================"
puts ""
