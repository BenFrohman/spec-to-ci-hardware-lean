// LACT-24V-50 Machined Aluminum Housing, Motor Flange, and Extruded Heatsink
include <params.scad>

module motor_flange_holes() {
    // Central pilot bore
    translate([-1, housing_width_mm / 2, housing_height_mm / 2])
        rotate([0, 90, 0])
            cylinder(h = wall_thickness_mm + 2, r = pilot_bore_r_mm, $fn = 48);
    // 4x M3/M4 bolt-circle holes at 45, 135, 225, 315 degrees
    for (ang = [45, 135, 225, 315]) {
        dy = (motor_bcd_mm / 2) * cos(ang);
        dz = (motor_bcd_mm / 2) * sin(ang);
        translate([-1, housing_width_mm / 2 + dy, housing_height_mm / 2 + dz])
            rotate([0, 90, 0])
                cylinder(h = thread_engagement_mm + 2, r = bolt_hole_r_mm, $fn = 24);
    }
}

module heatsink_fins() {
    fin_span = fin_count * fin_thickness_mm + (fin_count - 1) * fin_gap_mm;
    y_start = (housing_width_mm - fin_span) / 2;
    for (i = [0 : fin_count - 1]) {
        y_pos = y_start + i * (fin_thickness_mm + fin_gap_mm);
        translate([wall_thickness_mm, y_pos, housing_height_mm])
            cube([cavity_len_mm, fin_thickness_mm, fin_height_mm]);
    }
}

module actuator_enclosure() {
    union() {
        difference() {
            cube([housing_len_mm, housing_width_mm, housing_height_mm]);
            // Internal linear carriage cavity
            translate([wall_thickness_mm, wall_thickness_mm, wall_thickness_mm])
                cube([
                    cavity_len_mm,
                    housing_width_mm - 2 * wall_thickness_mm,
                    housing_height_mm - 2 * wall_thickness_mm
                ]);
            motor_flange_holes();
        }
        heatsink_fins();
    }
}
