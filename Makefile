.PHONY: all clean clean-all

clean-all:
	make -C parallel/hybrid_island clean
	make -C parallel/mpi_island clean
	make -C parallel/mpi_master_slave clean
	make -C serial clean

clean-outputs:
	rm -f parallel/hybrid_island/outputs/*
	rm -f parallel/mpi_island/outputs/*
	rm -f parallel/mpi_master_slave/outputs/*
	rm -f serial/outputs/*
