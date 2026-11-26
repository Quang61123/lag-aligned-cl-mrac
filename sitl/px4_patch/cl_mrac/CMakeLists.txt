px4_add_module(
	MODULE modules__cl_mrac
	MAIN cl_mrac
	COMPILE_FLAGS
		-Wno-double-promotion -Wno-float-equal -Wno-cast-align
	SRCS
		ClMrac.cpp
	)
