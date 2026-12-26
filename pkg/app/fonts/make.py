"""Cuts the two fonts of Hades out of Lucide 1.96.0 and Barlow Condensed. Needs fonttools.
Run it in a folder that holds lucide.ttf and codepoints.json (lucide-static, folder font) and
BarlowCondensed-Medium.ttf (github.com/google/fonts, ofl/barlowcondensed)."""
import json,subprocess,base64,os
from fontTools.ttLib import TTFont
M={"arrow.clockwise":"rotate-cw","arrow.up":"arrow-up","checkmark":"check","checkmark.circle":"circle-check","checkmark.circle.fill":"circle-check-big","chevron.down":"chevron-down","chevron.left":"chevron-left","chevron.right":"chevron-right","circle":"circle","clock":"clock","doc.text":"file-text","exclamationmark.triangle.fill":"triangle-alert","eye":"eye","folder":"folder","gearshape":"settings","globe":"globe","info.circle.fill":"info","lightbulb":"lightbulb","magnifyingglass":"search","pencil":"pencil","person":"user","plusminus":"diff","sidebar.left":"panel-left","terminal":"terminal","tray.and.arrow.up":"upload","wrench":"wrench","xmark":"x","xmark.circle":"circle-x"}
cp=json.load(open("codepoints.json")); miss=[v for v in M.values() if v not in cp]; print("missing",miss)
def sub(src,out,uni,extra=[]): subprocess.check_call(["pyftsubset",src,"--unicodes="+uni,"--output-file="+out,"--no-hinting","--desubroutinize","--name-IDs=*",*extra])
t=TTFont("lucide.ttf")
for k in ("GSUB","GPOS","GDEF"):
    if k in t: del t[k]
t.save("l.ttf")
sub("l.ttf","hades-icons.ttf",",".join("U+%X"%cp[v] for v in M.values()))
sub("BarlowCondensed-Medium.ttf","hades-headings.ttf","U+20-7E,U+A0-17F,U+2010-2026,U+20AC,U+2122",["--layout-features=*"])
for f in ("hades-icons.ttf","hades-headings.ttf"):
    t=TTFont(f); print(f,os.path.getsize(f),len(t.getGlyphOrder()),t["head"].unitsPerEm,"asc",t["hhea"].ascent,"desc",t["hhea"].descent)
json.dump({k:cp[v] for k,v in M.items()},open("map.json","w"),indent=0)
t=TTFont("hades-icons.ttf"); g=t["glyf"]; c=t.getBestCmap(); n=c[cp["settings"]]; print("settings box",g[n].xMin,g[n].yMin,g[n].xMax,g[n].yMax,"adv",t["hmtx"][n])
