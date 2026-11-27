f="/home/administrator/lx2160a/openwrt/build_dir/target-aarch64_generic_musl/linux-armsr_armv8/linux-6.18.55/drivers/net/ethernet/freescale/dpaa2/dpaa2-mac.c"
s=open(f).read()
old="""	err = dpmac_get_api_version(mac->mc_io, 0, &mac->ver_major, &mac->ver_minor);"""
new="""	netdev_info(net_dev, "MC-DPMAC: eth_if=%u link_type=%u max_rate=%u mc_ver=%u.%u\\n",
		    mac->attr.eth_if, mac->attr.link_type, mac->attr.max_rate, 0u, 0u);
	err = dpmac_get_api_version(mac->mc_io, 0, &mac->ver_major, &mac->ver_minor);"""
assert old in s
if "MC-DPMAC" not in s:
    s=s.replace(old,new,1); open(f,"w").write(s); print("patched")
else: print("already")
