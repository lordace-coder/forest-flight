float channel_x(float z) {
	if (region_index == 1) { return -155.0 + 88.0 * sin(z * 0.008) + 13.0 * sin(z * 0.032); }
	if (region_index == 2) { return 148.0 + 116.0 * sin(z * 0.006 + 1.4) - 35.0 * sin(z * 0.016); }
	return 31.0 + 5.0 * sin(z * 0.046) + smoothstep(173.0, 325.0, abs(z)) * (44.0 * sin(z * 0.009) + 23.0 * sin(z * 0.017));
}
