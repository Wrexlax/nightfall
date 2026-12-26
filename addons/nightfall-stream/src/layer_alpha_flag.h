#pragma once
// Layer Alpha test (Advanced > Legacy, this run only): with Flag on, every
// see-through layer the app marks (property nightfall_alpha/straight) is sent
// to SteamVR with XR_COMPOSITION_LAYER_UNPREMULTIPLIED_ALPHA_BIT. Godot 4.7's
// set_alpha_blend(true) sets only XR_COMPOSITION_LAYER_BLEND_TEXTURE_SOURCE_ALPHA_BIT.
#include <godot_cpp/classes/open_xr_extension_wrapper_extension.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/typed_array.hpp>

namespace godot {

class NightfallLayerAlpha : public OpenXRExtensionWrapperExtension {
	GDCLASS(NightfallLayerAlpha, OpenXRExtensionWrapperExtension)

	bool flag_on = false;
	uint64_t seen = 0;
	uint64_t flagged = 0;

protected:
	static void _bind_methods();

public:
	void set_flag_mode(bool p_on) { flag_on = p_on; }
	bool get_flag_mode() const { return flag_on; }
	Dictionary counts() const;

	TypedArray<Dictionary> _get_viewport_composition_layer_extension_properties() override;
	Dictionary _get_viewport_composition_layer_extension_property_defaults() override;
	uint64_t _set_viewport_composition_layer_and_get_next_pointer(const void *p_layer, const Dictionary &p_property_values, void *p_next_pointer) override;
};

} // namespace godot
