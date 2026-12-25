// Small models drawn in one go (0.41.31, scripts/layered.gd): the loot boxes, doors, guns and backpacks were built from
// up to 11 little textures, and each one was a draw call (and more for its shadow). tools/gen_layered.gd stacks those
// textures into one array and joins each mesh's surfaces: the vertex colour's alpha says which layer (255 = the loot
// decals' sheet), its rgb is the old material's colour. Lit like the imported materials (matte).
uniform sampler2DArray layers : source_color, filter_nearest_mipmap, repeat_enable;
uniform sampler2D decals : source_color, filter_nearest_mipmap, repeat_enable;
varying flat float layer;

void vertex() {
	layer = round(COLOR.a * 255.0);
}

void fragment() {
	vec3 texel = layer > 254.5 ? textureGrad(decals, UV, dFdx(UV), dFdy(UV)).rgb
		: textureGrad(layers, vec3(UV, layer), dFdx(UV), dFdy(UV)).rgb;
	vec3 tint = COLOR.rgb;
	if (!OUTPUT_IS_SRGB) {   // (as the engine's own materials do: the Compatibility renderer works in sRGB)
		tint = mix(pow((tint + 0.055) / 1.055, vec3(2.4)), tint / 12.92, lessThan(tint, vec3(0.04045)));
	}
	ALBEDO = texel * tint;
	ROUGHNESS = 1.0;
	METALLIC = 0.0;
}
