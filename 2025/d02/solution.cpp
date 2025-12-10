#include <bits/stdc++.h>
using namespace std;

using ll = long long;

static vector<pair<ll, ll>> parse_ranges(const string &raw) {
    vector<pair<ll, ll>> ranges;
    string token;

    auto flush_token = [&](string tok) {
        tok.erase(remove_if(tok.begin(), tok.end(),
                            [](unsigned char c) { return static_cast<bool>(isspace(c)); }),
                  tok.end());
        if (tok.empty()) return;
        const auto dash = tok.find('-');
        if (dash == string::npos) return;
        ll lo = stoll(tok.substr(0, dash));
        ll hi = stoll(tok.substr(dash + 1));
        if (lo > hi) swap(lo, hi);
        ranges.emplace_back(lo, hi);
    };

    for (char ch : raw) {
        if (ch == ',') {
            flush_token(token);
            token.clear();
        } else {
            token.push_back(ch);
        }
    }
    flush_token(token);

    return ranges;
}

static vector<pair<ll, ll>> merge_ranges(vector<pair<ll, ll>> ranges) {
    if (ranges.empty()) return {};
    sort(ranges.begin(), ranges.end());
    vector<pair<ll, ll>> merged;
    merged.push_back(ranges.front());
    for (size_t i = 1; i < ranges.size(); ++i) {
        auto [lo, hi] = ranges[i];
        if (lo <= merged.back().second + 1) {
            merged.back().second = max(merged.back().second, hi);
        } else {
            merged.emplace_back(lo, hi);
        }
    }
    return merged;
}

int main() {
    ios::sync_with_stdio(false);
    cin.tie(nullptr);

    const string input((istreambuf_iterator<char>(cin)), istreambuf_iterator<char>());
    auto merged = merge_ranges(parse_ranges(input));
    if (merged.empty()) {
        cout << 0 << '\n';
        return 0;
    }

    const ll max_high = merged.back().second;
    int max_digits = 0;
    for (ll x = max_high; x > 0; x /= 10) ++max_digits;
    if (max_high == 0) max_digits = 1;

    vector<ll> pow10(max_digits + 1, 1);
    for (int i = 1; i <= max_digits; ++i) pow10[i] = pow10[i - 1] * 10LL;

    auto contains = [&](ll value) {
        auto it = upper_bound(
            merged.begin(), merged.end(), make_pair(value, LLONG_MAX),
            [](const pair<ll, ll> &lhs, const pair<ll, ll> &rhs) { return lhs.first < rhs.first; });
        if (it == merged.begin()) return false;
        --it;
        return it->first <= value && value <= it->second;
    };

    ll total = 0;
    unordered_set<ll> added;
    for (int pat_len = 1; pat_len <= max_digits; ++pat_len) {
        const ll start = pow10[pat_len - 1];
        const ll end = pow10[pat_len] - 1;
        const int max_rep = max_digits / pat_len;
        if (max_rep < 2) continue;  // need at least two repeats
        for (ll base = start; base <= end; ++base) {
            const string chunk = to_string(base);
            string built = chunk;
            // Repeat the chunk; stop when total length would exceed max_digits.
            for (int rep = 2; rep <= max_rep; ++rep) {
                built += chunk;
                const ll candidate = stoll(built);
                if (candidate > max_high) break;  // larger bases will only increase the value
                if (contains(candidate) && added.insert(candidate).second) {
                    total += candidate;
                }
            }
        }
    }

    cout << total << '\n';
    return 0;
}

