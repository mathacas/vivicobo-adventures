// The sonar's one clock (SonarFx ring, floor_clean, grass_blades, rug): the ring front and the dirt
// reveal both come from this, so the ring is always the leading edge of the green gradient.
// Anticipation (the ring pulls in, nothing revealed yet), then a burst that eases out to `reach`.
const float SONAR_ANT = 0.15;     // s
const float SONAR_TRAVEL = 0.8;   // s the ring takes from the robot's edge to `reach`
const float SONAR_R0 = 0.2;       // m: where the burst starts

// Ring radius at `age`.
float sonar_front_at(float age, float reach) {
	float u = clamp((age - SONAR_ANT) / SONAR_TRAVEL, 0.0, 1.0);
	return SONAR_R0 + (reach - SONAR_R0) * (1.0 - pow(1.0 - u, 3.0));
}

// Age at which the ring reaches distance `dd` (inverse of the above).
float sonar_arrive(float dd, float reach) {
	float k = clamp((dd - SONAR_R0) / (reach - SONAR_R0), 0.0, 1.0);
	float u = 1.0 - pow(1.0 - k, 1.0 / 3.0);
	return dd <= SONAR_R0 ? SONAR_ANT : SONAR_ANT + SONAR_TRAVEL * u;
}
