database -open waves -vcd -into waves.vcd -default
probe -create test -all -depth all -database waves
run
exit
