#!/usr/bin/env python3
"""Refreshes TrepGathering's Data_Fallback.lua (node kinds and zone names) from TrepDB's Data_Nodes.lua.
Usage: python3 -I make_fallback.py <TrepDB/Data_Nodes.lua> <TrepGathering/Data_Fallback.lua>
The data itself is built in the TrepDB repository (tools/rebuild.py)."""
import sys
s = open(sys.argv[1]).read()
def block(name):
    a = s.index("G.%s = {" % name)
    return s[a:s.index("\n}\n", a) + 3]
open(sys.argv[2], "w").write(
    "-- Fallback copy of TrepDB's node kinds (skill thresholds, yields) and zone names, so tooltips and zone names work\n"
    "-- even when TrepDB is missing. Generated from TrepDB's Data_Nodes.lua: refresh with tools/make_fallback.py.\n"
    "local _, ns = ...\nlocal G = {}\n" + block("kinds") + block("zones") +
    "ns.FallbackKinds, ns.FallbackZones = G.kinds, G.zones\n")
