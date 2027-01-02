// Which cells of the building atlases are painted metal or enamel (kit_atlas.gdshader's `glossy`), by texture name.
// node tools/gen_glossy.js   (after adding textures to an atlas)
const fs = require("fs"), root = __dirname + "/../";
const METAL = new RegExp("metal|steel|iron$|(^|_)tin(_|$)|drum|dbr_tank|_dmp_|trk|cont_|loco|enamel|ribbed|brass|bronze|clad|dbr_xf" +
	"|police_navy|^wine$|car_|porc|hull|rip_(pipe|yellow|navy|red|orange|white|teal|locker|machine)|rq_(crane|corr|barge)|rs_tank" +
	"|ride_|shutter|pk_(corr|frame|track|elec)|th_marble|terrazzo");
const cell = i => i < 64 ? [i % 8, i >> 3] : i < 128 ? [8 + (i - 64) % 8, (i - 64) >> 3] : [(i - 128) % 16, 8 + ((i - 128) >> 4)];
for (const atlas of ["kit", "riptide", "park"]) {
	const rows = Array(16).fill(0), names = JSON.parse(fs.readFileSync(`${root}art_source/textures/${atlas}_atlas.json`));
	names.forEach((name, i) => {
		if (!METAL.test(name) || /burnt|carpet|carton|cardboard|scorch/.test(name)) return;
		const [x, y] = cell(i);
		rows[y] |= 1 << x;
	});
	const file = `${root}assets/materials/${atlas}_atlas.tres`;
	const text = fs.readFileSync(file, "utf8").replace(/shader_parameter\/glossy = .*\n/, "");
	fs.writeFileSync(file, text + `shader_parameter/glossy = PackedInt32Array(${rows.join(", ")})\n`);
}
