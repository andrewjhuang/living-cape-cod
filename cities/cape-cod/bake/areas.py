"""Named areas for Cape Cod and the Islands from the OpenStreetMap extract: the town limits (admin_level 8; Nantucket, a town and county in one, is level 6), clipped to the
city's bounds. Massachusetts towns reach out over the water, so each is trimmed to the bounds and keeps its largest piece.

  .geo/venv-world/bin/python cities/cape-cod/bake/areas.py .geo/cape-cod/osm/region.osm.pbf cities/cape-cod/areas.geojson"""
import sys, json, osmium, shapely, shapely.wkb
from shapely.geometry import box, mapping

src, out = sys.argv[1], sys.argv[2]
b = json.load(open('cities/cape-cod/city.json'))['bounds']; FRAME = box(b['west'], b['south'], b['east'], b['north'])
wkb = osmium.geom.WKBFactory()
best = {}
fp = osmium.FileProcessor(src).with_areas().with_filter(osmium.filter.KeyFilter('boundary'))
for o in fp:
    if not o.is_area(): continue
    t = o.tags
    lvl, n = t.get('admin_level'), t.get('name', '')
    if t.get('boundary') != 'administrative' or not n: continue
    if not (lvl == '8' or (lvl == '6' and n.startswith('Nantucket'))): continue
    try: g = shapely.wkb.loads(wkb.create_multipolygon(o), hex=True)
    except Exception: continue
    g = g if g.is_valid else g.buffer(0)
    c = g.intersection(FRAME)
    if c.is_empty or c.area < 1e-6: continue
    n = 'Nantucket' if n.startswith('Nantucket') else n
    if n not in best or c.area > best[n].area: best[n] = c
feats = [{'type': 'Feature', 'properties': {'name': n}, 'geometry': mapping(shapely.set_precision(g.simplify(0.0001), 1e-5))} for n, g in sorted(best.items())]
json.dump({'type': 'FeatureCollection', 'features': feats}, open(out, 'w'), separators=(',', ':'))
print(len(feats), 'areas written to', out, ':', ', '.join(sorted(best)))
