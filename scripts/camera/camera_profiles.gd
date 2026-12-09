extends RefCounted
## Static factory for the three camera profiles.
## Only intensity changes between profiles; the contract keeps tuning in camera_profile.gd.

const CameraProfile = preload("res://scripts/camera/camera_profile.gd")

const NAME_TACTICAL := "TACTICAL"
const NAME_ACTION := "ACTION"
const NAME_CINEMATIC := "CINEMATIC"


static func make(profile_name: String) -> Resource:
	var p := CameraProfile.new()
	match profile_name.to_upper():
		"TACTICAL":
			p.profile_name = NAME_TACTICAL
			p.intensity = 0.55
		"ACTION":
			p.profile_name = NAME_ACTION
			p.intensity = 1.0
		"CINEMATIC":
			p.profile_name = NAME_CINEMATIC
			p.intensity = 1.30
		"KINETIC":
			# Experimental de laboratório: antecipação, assimetria, inércia e FOV de sprint ~79.
			p.profile_name = "KINETIC"
			p.intensity = 1.15
			p.fov_sprint_add = 4.0
			p.fov_max_continuous_add = 7.0
			p.anticipation_min = 0.55
			p.anticipation_max = 1.15
			p.anticipation_gain = 1.4
			p.look_shift_x = 0.35
			p.lateral_lead = 0.35
			p.turn_threshold_deg = 55.0
			p.turn_cooldown = 0.25
			p.turn_gain = 1.7
			p.position_response = 4.5
			p.yaw_response = 5.0
			p.roll_response = 5.5
			p.yaw_gain = 3.6
			p.roll_gain = 0.9
			p.impulse_gain = 1.2
		"TACTICAL+":
			# Experimental de laboratório: elevação defensiva, leitura e menos órbita/banking.
			p.profile_name = "TACTICAL+"
			p.intensity = 0.65
			p.fov_run_add = 2.0
			p.fov_sprint_add = 1.0
			p.camera_lift = 0.85
			p.yaw_gain = 1.2
			p.roll_gain = 0.3
			p.backward_yaw_scale = 1.0
			p.threat_bias = 0.65
			p.pitch_gain = 2.4
			p.anticipation_min = 0.25
			p.anticipation_max = 0.6
			p.position_response = 8.0
			p.yaw_response = 4.5
			p.turn_threshold_deg = 85.0
			p.turn_gain = 0.6
		_:
			return null
	return p


static func lab_names() -> PackedStringArray:
	return PackedStringArray(["KINETIC", "TACTICAL+"])


static func names() -> PackedStringArray:
	return PackedStringArray([NAME_TACTICAL, NAME_ACTION, NAME_CINEMATIC])
