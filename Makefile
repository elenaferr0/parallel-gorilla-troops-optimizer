.PHONY: all clean clean-all clean-outputs

clean-all:
	make -C parallel/hybrid_island clean
	make -C parallel/hybrid_master_slave clean
	make -C parallel/mpi_island clean
	make -C parallel/mpi_master_slave clean
	make -C serial clean

clean-outputs:
	rm -rf parallel/hybrid_island/output/*
	rm -rf parallel/hybrid_master_slave/output/*
	rm -rf parallel/mpi_island/output/*
	rm -rf parallel/mpi_master_slave/output/*
	rm -rf serial/output/*
