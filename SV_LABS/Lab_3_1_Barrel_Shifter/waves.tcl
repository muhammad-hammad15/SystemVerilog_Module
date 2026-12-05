database -open waves -vcd -into waves.vcd -default
probe -create testbench -all -depth all -database waves
run
exit
