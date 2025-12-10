#include <iostream>
#include <string>

int main() {
    int position = 50;
    long long zero_hits = 0;

    std::string line;
    while (std::getline(std::cin, line)) {
        if (line.empty()) {
            continue;
        }

        char direction = line[0];
        long long distance = std::stoll(line.substr(1));

        long long first_hit = 0;
        if (direction == 'L') {
            first_hit = (position == 0) ? 100 : position;
        } else if (direction == 'R') {
            first_hit = (position == 0) ? 100 : (100 - position);
        } else {
            std::cerr << "Unexpected direction: " << direction << '\n';
            return 1;
        }

        if (distance >= first_hit) {
            zero_hits += 1 + (distance - first_hit) / 100;
        }

        if (direction == 'L') {
            position = (position - (distance % 100)) % 100;
            if (position < 0) {
                position += 100;
            }
        } else if (direction == 'R') {
            position = (position + (distance % 100)) % 100;
        }
    }

    std::cout << zero_hits << '\n';
    return 0;
}