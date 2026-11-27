f="/home/administrator/lx2160a/openwrt/build_dir/target-aarch64_generic_musl/linux-armsr_armv8/linux-6.18.55/drivers/spi/spi-nxp-fspi.c"
s=open(f).read()
old="""	map = syscon_regmap_lookup_by_compatible("fsl,ls1028a-dcfg");
	if (IS_ERR(map)) {"""
new="""	map = syscon_regmap_lookup_by_compatible("fsl,ls1028a-dcfg");
	if (IS_ERR(map))
		map = syscon_regmap_lookup_by_compatible("fsl,ls2080a-dcfg");
	if (IS_ERR(map)) {"""
assert old in s, "anchor"
if "ls2080a-dcfg" not in s:
    open(f,"w").write(s.replace(old,new,1)); print("patched")
else: print("already")
