BUN := bun

.PHONY: all run-d01 run-d02 run-d04 run-d07 clean

all: run-d01 run-d02 run-d04 run-d07

run-d01:
	$(BUN) d01/solution.ts < d01/input.txt

run-d02:
	$(BUN) d02/solution.ts < d02/input.txt

run-d04:
	$(BUN) d04/solution.ts < d04/input.txt

run-d07:
	$(BUN) d07/solution.ts < d07/index.txt

clean:
	rm -rf bin
