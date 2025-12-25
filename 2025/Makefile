BUN := bun

.PHONY: all run-d01 run-d02 clean

all: run-d01 run-d02

run-d01:
	$(BUN) d01/solution.ts < d01/input.txt

run-d02:
	$(BUN) d02/solution.ts < d02/input.txt

clean:
	rm -rf bin
