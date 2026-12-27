// LACT-24V-50 Complete Electro-Mechanical Actuator Assembly
include <params.scad>
use <enclosure.scad>

carriage_pos_mm = 25; // Nominal mid-stroke (0 .. stroke_mm)

module leadscrew_and_motor() {
    // Motor body mounted externally on -X flange
    color([0.2, 0.2, 0.25])
    translate([-42, (housing_width_mm - 42) / 2, (housing_height_mm - 42) / 2])
        cube([42, 42, 42]);
    // Trapezoidal leadscrew spanning cavity
    color([0.75, 0.75, 0.8])
    translate([0, housing_width_mm / 2, housing_height_mm / 2])
        rotate([0, 90, 0])
            cylinder(h = housing_len_mm - wall_thickness_mm, r = 4, $fn = 32);
}

module linear_carriage(pos_mm) {
    x0 = wall_thickness_mm + endstop_margin_mm + pos_mm;
    color([0.15, 0.45, 0.85])
    translate([x0, wall_thickness_mm + 6, wall_thickness_mm + 6])
        cube([
            carriage_len_mm,
            housing_width_mm - 2 * wall_thickness_mm - 12,
            housing_height_mm - 2 * wall_thickness_mm - 18
        ]);
}

module controller_pcb() {
    color([0.1, 0.5, 0.2])
    translate([wall_thickness_mm + 4, wall_thickness_mm + 4, housing_height_mm - wall_thickness_mm - 5])
        cube([cavity_len_mm - 8, housing_width_mm - 2 * wall_thickness_mm - 8, 2]);
}

module actuator_assembly(pos_mm = carriage_pos_mm) {
    actuator_enclosure();
    leadscrew_and_motor();
    linear_carriage(pos_mm);
    controller_pcb();
}

actuator_assembly(carriage_pos_mm);
