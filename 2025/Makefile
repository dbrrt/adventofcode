CXX := g++
CXXFLAGS := -std=c++20 -O2 -Wall -Wextra -pedantic

BIN_DIR := bin

.PHONY: all d01 d02 run-d01 run-d02 clean

all: run-d01 run-d02

$(BIN_DIR):
	mkdir -p $(BIN_DIR)

$(BIN_DIR)/d01: d01/solution.cpp | $(BIN_DIR)
	$(CXX) $(CXXFLAGS) -o $@ $<

$(BIN_DIR)/d02: d02/solution.cpp | $(BIN_DIR)
	$(CXX) $(CXXFLAGS) -o $@ $<

d01: $(BIN_DIR)/d01
d02: $(BIN_DIR)/d02

run-d01: d01
	./$(BIN_DIR)/d01 < d01/input.txt

run-d02: d02
	./$(BIN_DIR)/d02 < d02/input.txt

clean:
	rm -rf $(BIN_DIR)
