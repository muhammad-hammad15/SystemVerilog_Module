# Run from sim/ using make individual, make TC06, or make run.
SIM ?= xrun
TEST ?= all
XRUN ?= xrun
TEST_TARGETS := TC01 TC02 TC03 TC04 TC05 TC06 TC07 TC08 TC09 TC10 TC11 TC12 TC13 TC14 TC15 TC16 TC17 TC18
.DEFAULT_GOAL := run
.NOTPARALLEL:
.PHONY: run test all individual audit clean help $(TEST_TARGETS)

all: run

test: run

# Launch a separate simulator process for every test; continue if one fails.
individual:
	@set -eu; \
	mkdir -p ../results; \
	summary=../results/individual_summary.log; \
	printf '%s\n' 'AXI individual-test regression (18 independent simulations)' > "$$summary"; \
	passed=0; failed=0; \
	for tag in $(TEST_TARGETS); do \
	  printf '\n===== Running %s =====\n' "$$tag"; \
	  if $(MAKE) --no-print-directory "$$tag"; then \
	    printf '%s\n' "$$tag PASS - $$tag.log" | tee -a "$$summary"; \
	    passed=$$((passed+1)); \
	  else \
	    printf '%s\n' "$$tag FAIL - inspect $$tag.log or terminal output" | tee -a "$$summary"; \
	    failed=$$((failed+1)); \
	  fi; \
	done; \
	printf '\nTOTAL=18 PASS=%s FAIL=%s\n' "$$passed" "$$failed" | tee -a "$$summary"; \
	if [ "$$failed" -eq 0 ]; then \
	  echo 'INDIVIDUAL_REGRESSION=PASS' | tee -a "$$summary"; \
	else \
	  echo 'INDIVIDUAL_REGRESSION=FAIL' | tee -a "$$summary"; exit 1; \
	fi

run:
	@set -eu; \
	case "$(TEST)" in \
	  all|ALL|0) number=0; tag=all; log=../results/simulation.log; wave=axi_interconnect.vcd; expected=18/18; count=18 ;; \
	  [1-9]|0[1-9]|1[0-8]) number=$$(printf '%s' '$(TEST)' | sed 's/^0//'); tag=$$(printf 'TC%02d' "$$number"); log=../results/$$tag.log; wave=$$tag.vcd; expected=1/1; count=1 ;; \
	  *) echo 'Invalid TEST. Use all or an integer from 1 to 18.' >&2; exit 2 ;; \
	esac; \
	if [ "$(SIM)" != xrun ]; then \
	  if [ "$$number" != 0 ]; then echo 'Individual tests use Xcelium (SIM=xrun).' >&2; exit 2; fi; \
	  bash ../run_sim.sh "$(SIM)"; exit 0; \
	fi; \
	mkdir -p ../results; \
	command -v "$(XRUN)" >/dev/null 2>&1 || { echo 'Xcelium not found. Load your simulator environment.' >&2; exit 127; }; \
	rm -f "$$log" "$$wave"; \
	echo "Running $$tag; log: $$log; waveform: $$wave"; \
	"$(XRUN)" -64bit -sv -clean -xmlibdirname xcelium_testselect.d \
	  -f files.f -top tb_axi_interconnect -access +rwc -licqueue \
	  +TESTCASE=$$number +WAVEFILE=$$wave -l "$$log"; \
	grep -Fxq "TEST_RESULT=PASS SV_TESTS=$$expected" "$$log" || { echo 'FAIL: expected PASS summary missing' >&2; exit 1; }; \
	actual=$$(grep -c '^PASS TC' "$$log" || true); \
	detailed=$$(grep -c '^TEST_SUMMARY TC' "$$log" || true); \
	[ "$$detailed" -eq "$$count" ] || { echo "FAIL: detailed test summaries missing; check updated testbench" >&2; exit 1; }; \
	[ "$$actual" -eq "$$count" ] || { echo "FAIL: expected $$count PASS entries, got $$actual" >&2; exit 1; }; \
	if [ "$$number" != 0 ]; then \
	  grep -q "^START $$tag " "$$log" && grep -q "^PASS $$tag " "$$log" && grep -Fxq "SELECTED_TEST=$$tag" "$$log" || { echo 'FAIL: wrong testcase ran' >&2; exit 1; }; \
	fi; \
	if grep -Eq '(\*F,|\*E,|\*\* Fatal:|\*\* Error:|Fatal:|Error-\[)' "$$log"; then echo 'FAIL: simulator errors; inspect log' >&2; exit 1; fi; \
	echo "PASS: $$tag ($$expected). Log: $$log"; \
	if [ -s "$$wave" ]; then echo "Waveform: $$wave"; else echo "WARNING: waveform not generated: $$wave" >&2; fi

$(TEST_TARGETS):
	@$(MAKE) --no-print-directory run TEST=$(patsubst TC%,%,$@)

audit:
	python3 ../docs/check_interfaces.py

# Preserve logs, individual waveforms and saved GTKWave configurations.
clean:
	rm -rf xcelium.d xcelium_testselect.d xrun.history xrun.log simv simv.daidir csrc work transcript vsim.wlf

help:
	@echo 'make individual   Run TC01-TC18 separately; save 18 logs and waveforms'
	@echo 'make run          Run all 18 tests in one simulation'
	@echo 'make run TEST=6   Run only TC06'
	@echo 'make TC12         Run only TC12 (TC01 through TC18 supported)'
	@echo 'make audit        Run the existing interface source audit'

