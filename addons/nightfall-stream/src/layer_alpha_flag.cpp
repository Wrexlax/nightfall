#include "layer_alpha_flag.h"

#include <cstdint>
#include <godot_cpp/core/class_db.hpp>

using namespace godot;

namespace {
// The start of XrCompositionLayerBaseHeader (type, next, layerFlags).
struct LayerHeader {
	int32_t type;
	const void *next;
	uint64_t layerFlags;
};
constexpr uint64_t SOURCE_ALPHA_BIT = 0x00000002; // XR_COMPOSITION_LAYER_BLEND_TEXTURE_SOURCE_ALPHA_BIT
constexpr uint64_t UNPREMULTIPLIED_ALPHA_BIT = 0x00000004; // XR_COMPOSITION_LAYER_UNPREMULTIPLIED_ALPHA_BIT
const char *PROP = "nightfall_alpha/straight";
} // namespace

void NightfallLayerAlpha::_bind_methods() {
	ClassDB::bind_method(D_METHOD("set_flag_mode", "on"), &NightfallLayerAlpha::set_flag_mode);
	ClassDB::bind_method(D_METHOD("get_flag_mode"), &NightfallLayerAlpha::get_flag_mode);
	ClassDB::bind_method(D_METHOD("counts"), &NightfallLayerAlpha::counts);
}

Dictionary NightfallLayerAlpha::counts() const {
	Dictionary d;
	d["seen"] = (int64_t)seen;
	d["flagged"] = (int64_t)flagged;
	return d;
}

TypedArray<Dictionary> NightfallLayerAlpha::_get_viewport_composition_layer_extension_properties() {
	TypedArray<Dictionary> list;
	Dictionary p;
	p["name"] = PROP;
	p["type"] = Variant::BOOL;
	p["hint"] = PROPERTY_HINT_NONE;
	p["hint_string"] = "";
	p["usage"] = PROPERTY_USAGE_DEFAULT;
	list.push_back(p);
	return list;
}

Dictionary NightfallLayerAlpha::_get_viewport_composition_layer_extension_property_defaults() {
	Dictionary d;
	d[PROP] = false;
	return d;
}

uint64_t NightfallLayerAlpha::_set_viewport_composition_layer_and_get_next_pointer(const void *p_layer, const Dictionary &p_property_values, void *p_next_pointer) {
	if (p_layer != nullptr) {
		LayerHeader *h = const_cast<LayerHeader *>(static_cast<const LayerHeader *>(p_layer));
		seen++;
		const bool want = flag_on && (h->layerFlags & SOURCE_ALPHA_BIT) && bool(p_property_values.get(PROP, false));
		if (want) {
			h->layerFlags |= UNPREMULTIPLIED_ALPHA_BIT;
			flagged++;
		} else {
			h->layerFlags &= ~UNPREMULTIPLIED_ALPHA_BIT;
		}
	}
	return reinterpret_cast<uint64_t>(p_next_pointer);
}
