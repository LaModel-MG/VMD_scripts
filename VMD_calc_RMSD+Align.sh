#!/bin/bash
# ============================================================
# rmsd_fragments.sh
# Calculate RMSD between two fragments with proper alignment
# ============================================================

set -e

usage() {
    echo "Usage: $0 [OPTIONS] <mol1> <frag1> <mol2> <frag2>"
    echo ""
    echo "Options:"
    echo "  -a, --align              Align fragments before RMSD"
    echo "  -s, --align-sel SEL      Custom alignment selection"
    echo "  -o, --output FILE        Output file (default: rmsd_result.dat)"
    echo "  --save-aligned           Save aligned structures"
    echo "  -h, --help               Show help"
    exit 1
}

# Defaults
DO_ALIGN="false"
ALIGN_SEL=""
OUTPUT_FILE="rmsd_result.dat"
SAVE_ALIGNED="false"

# Parse options
while [[ $# -gt 0 ]]; do
    case $1 in
        -a|--align)
            DO_ALIGN="true"
            shift
            ;;
        -s|--align-sel)
            ALIGN_SEL="$2"
            DO_ALIGN="true"
            shift 2
            ;;
        -o|--output)
            OUTPUT_FILE="$2"
            shift 2
            ;;
        --save-aligned)
            SAVE_ALIGNED="true"
            shift
            ;;
        -h|--help)
            usage
            ;;
        -*)
            echo "❌ Unknown option: $1"
            usage
            ;;
        *)
            break
            ;;
    esac
done

if [ $# -ne 4 ]; then
    echo "❌ Error: 4 arguments required."
    usage
fi

MOL1="$1"
FRAG1="$2"
MOL2="$3"
FRAG2="$4"

# Validate files
for file in "$MOL1" "$MOL2"; do
    if [ ! -f "$file" ]; then
        echo "❌ Error: File '$file' not found."
        exit 1
    fi
done

if ! command -v vmd &> /dev/null; then
    echo "❌ Error: VMD not found."
    exit 1
fi

# Set alignment selection
if [ -z "$ALIGN_SEL" ]; then
    ALIGN_SEL1="$FRAG1"
    ALIGN_SEL2="$FRAG2"
else
    ALIGN_SEL1="$ALIGN_SEL"
    ALIGN_SEL2="$ALIGN_SEL"
fi

# ------------------------------------------------------------
# Create TCL Script
# ------------------------------------------------------------
TCL_SCRIPT=$(mktemp /tmp/rmsd_XXXXXX.tcl)

cat > "$TCL_SCRIPT" << 'ENDTCL'
# ============================================================
# VMD RMSD with Proper Alignment
# ============================================================

# Read environment variables
set mol1_file $env(VMD_MOL1)
set frag1_sel $env(VMD_FRAG1)
set mol2_file $env(VMD_MOL2)
set frag2_sel $env(VMD_FRAG2)
set align_sel1 $env(VMD_ALIGN1)
set align_sel2 $env(VMD_ALIGN2)
set do_align $env(VMD_DO_ALIGN)
set save_aligned $env(VMD_SAVE_ALIGNED)
set output_file $env(VMD_OUTPUT)

puts "============================================"
puts "VMD RMSD Calculator"
puts "============================================"

# Load molecules
puts "\nLoading molecules..."
set mol1 [mol new $mol1_file type pdb waitfor all]
set mol2 [mol new $mol2_file type pdb waitfor all]
puts "  Mol 1 ID: $mol1 - $mol1_file"
puts "  Mol 2 ID: $mol2 - $mol2_file"

# Create RMSD selections
set sel1 [atomselect $mol1 "$frag1_sel"]
set sel2 [atomselect $mol2 "$frag2_sel"]

set n1 [$sel1 num]
set n2 [$sel2 num]

puts "\nRMSD Selections:"
puts "  Fragment 1: \"$frag1_sel\" - $n1 atoms"
puts "  Fragment 2: \"$frag2_sel\" - $n2 atoms"

if {$n1 == 0 || $n2 == 0} {
    puts "ERROR: Empty selection!"
    quit
}

# Calculate RMSD before alignment
if {$n1 == $n2} {
    set rmsd_before [measure rmsd $sel1 $sel2]
    puts [format "\nRMSD BEFORE alignment: %.4f A" $rmsd_before]
} else {
    set rmsd_before "N/A"
    puts "\nWARNING: Atom counts differ ($n1 vs $n2)"
}

# Perform alignment
set rmsd_after $rmsd_before

if {$do_align eq "true"} {
    puts "\n--------------------------------------------"
    puts "PERFORMING ALIGNMENT"
    puts "--------------------------------------------"
    
    # Create alignment selections
    set asel1 [atomselect $mol1 "$align_sel1"]
    set asel2 [atomselect $mol2 "$align_sel2"]
    
    set na1 [$asel1 num]
    set na2 [$asel2 num]
    
    puts "Alignment selections:"
    puts "  Mol 1: \"$align_sel1\" - $na1 atoms"
    puts "  Mol 2: \"$align_sel2\" - $na2 atoms"
    
    if {$na1 != $na2} {
        puts "ERROR: Alignment selections must have same number of atoms!"
        puts "  Got $na1 vs $na2"
        quit
    }
    
    if {$na1 == 0} {
        puts "ERROR: Alignment selection is empty!"
        quit
    }
    
    # Get coordinates before alignment
    puts "\nCoordinates BEFORE alignment (first 3 atoms of alignment selection):"
    set coords_before [$asel1 get {x y z}]
    for {set i 0} {$i < [expr min(3, $na1)]} {incr i} {
        set c [lindex $coords_before $i]
        puts [format "  Atom %d: (%.3f, %.3f, %.3f)" $i [lindex $c 0] [lindex $c 1] [lindex $c 2]]
    }
    
    # METHOD: Use measure fit to get transformation matrix
    # This aligns sel1 ONTO sel2 (sel2 is the reference/target)
    puts "\nCalculating transformation matrix..."
    set transformation_matrix [measure fit $asel1 $asel2]
    
    puts "Transformation matrix:"
    for {set i 0} {$i < 4} {incr i} {
        set row [lindex $transformation_matrix $i]
        puts [format "  | %9.5f %9.5f %9.5f %9.5f |" \
            [lindex $row 0] [lindex $row 1] [lindex $row 2] [lindex $row 3]]
    }
    
    # Apply transformation to ALL atoms of molecule 1
    puts "\nApplying transformation to molecule 1..."
    set move_sel [atomselect $mol1 "all"]
    $move_sel move $transformation_matrix
    $move_sel delete
    
    # CRITICAL: Update the atom selections after moving
    $sel1 update
    $asel1 update
    
    # Verify coordinates changed
    puts "\nCoordinates AFTER alignment (first 3 atoms of alignment selection):"
    set coords_after [$asel1 get {x y z}]
    for {set i 0} {$i < [expr min(3, $na1)]} {incr i} {
        set c [lindex $coords_after $i]
        puts [format "  Atom %d: (%.3f, %.3f, %.3f)" $i [lindex $c 0] [lindex $c 1] [lindex $c 2]]
    }
    
    # Calculate alignment RMSD (should be very small)
    set align_rmsd [measure rmsd $asel1 $asel2]
    puts [format "\nAlignment RMSD (should be ~0 if perfect): %.6f A" $align_rmsd]
    
    # Calculate RMSD after alignment
    if {$n1 == $n2} {
        set rmsd_after [measure rmsd $sel1 $sel2]
        puts [format "RMSD AFTER alignment: %.4f A" $rmsd_after]
    }
    
    # Save aligned structures
    if {$save_aligned eq "true"} {
        puts "\nSaving aligned structures..."
        
        set base1 [file rootname [file tail $mol1_file]]
        set base2 [file rootname [file tail $mol2_file]]
        
        set all1 [atomselect $mol1 "all"]
        set all2 [atomselect $mol2 "all"]
        
        $all1 writepdb "${base1}_aligned.pdb"
        $all2 writepdb "${base2}_reference.pdb"
        
        puts "  Saved: ${base1}_aligned.pdb"
        puts "  Saved: ${base2}_reference.pdb"
        
        $all1 delete
        $all2 delete
    }
    
    $asel1 delete
    $asel2 delete
}

# Final output
puts "\n============================================"
puts "FINAL RESULTS"
puts "============================================"
puts "Molecule 1: $mol1_file"
puts "  Fragment: \"$frag1_sel\" ($n1 atoms)"
puts "Molecule 2: $mol2_file"
puts "  Fragment: \"$frag2_sel\" ($n2 atoms)"
puts "--------------------------------------------"
if {$do_align eq "true"} {
    puts "Alignment: ENABLED"
    puts "  Align selection: \"$align_sel1\""
    if {$rmsd_before ne "N/A"} {
        puts [format "  RMSD before: %.4f A" $rmsd_before]
    }
}
puts "--------------------------------------------"
if {$n1 == $n2} {
    puts [format ">>> RMSD: %.4f A <<<" $rmsd_after]
} else {
    puts ">>> RMSD: N/A (unequal atoms) <<<"
}
puts "============================================"

# Write output file
set fout [open $output_file w]
puts $fout "# RMSD Calculation Results"
puts $fout "mol1: $mol1_file"
puts $fout "frag1: $frag1_sel"
puts $fout "atoms1: $n1"
puts $fout "mol2: $mol2_file"
puts $fout "frag2: $frag2_sel"
puts $fout "atoms2: $n2"
puts $fout "alignment: $do_align"
if {$do_align eq "true"} {
    puts $fout "align_selection: $align_sel1"
    if {$rmsd_before ne "N/A"} {
        puts $fout [format "rmsd_before: %.6f" $rmsd_before]
    }
}
if {$n1 == $n2} {
    puts $fout [format "rmsd: %.6f" $rmsd_after]
} else {
    puts $fout "rmsd: N/A"
}
close $fout

# Cleanup
$sel1 delete
$sel2 delete
mol delete $mol1
mol delete $mol2

puts "\nResults saved to: $output_file"
puts "Done!"

quit
ENDTCL

# ------------------------------------------------------------
# Run VMD
# ------------------------------------------------------------
echo "🔬 Running VMD RMSD Calculation"
echo "============================================"
echo "Molecule 1: $MOL1"
echo "Fragment 1: $FRAG1"
echo "Molecule 2: $MOL2"
echo "Fragment 2: $FRAG2"
echo "Alignment:  $DO_ALIGN"
[ "$DO_ALIGN" = "true" ] && echo "Align sel:  $ALIGN_SEL1"
echo "============================================"
echo ""

export VMD_MOL1="$MOL1"
export VMD_FRAG1="$FRAG1"
export VMD_MOL2="$MOL2"
export VMD_FRAG2="$FRAG2"
export VMD_ALIGN1="$ALIGN_SEL1"
export VMD_ALIGN2="$ALIGN_SEL2"
export VMD_DO_ALIGN="$DO_ALIGN"
export VMD_SAVE_ALIGNED="$SAVE_ALIGNED"
export VMD_OUTPUT="$OUTPUT_FILE"

vmd -dispdev text -e "$TCL_SCRIPT"

rm -f "$TCL_SCRIPT"

echo ""
echo "✅ Complete!"
