SIM ?= xrun
.PHONY: run clean audit
run:
	bash ../run_sim.sh $(SIM)
audit:
	python3 ../docs/check_interfaces.py
clean:
	rm -rf xcelium.d xrun.history xrun.log simv simv.daidir csrc work transcript vsim.wlf axi_interconnect.vcd
