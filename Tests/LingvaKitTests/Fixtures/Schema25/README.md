# Frozen schema 25 configuration

`feature-rule-v25.json` is the unmodified output of LingvaKit's v25 writer at `cd1ac7076eee8ab846eec484150d624754aea614` (package baseline `449d0c5`) on Apple Swift 6.4.4. The file is 6,274 bytes. Its SHA-256 is `c499f098b5aa59bcdf38d11647eafe215e8e22cf69d0544e57d616934d23330d`.

The synthetic variety `m05-schema25-fixture` selects built-in number and saves the named rule `require-plural`. The two occurrences select singular and plural forms, respectively. Their spoken form and morpheme spans are placeholders. The reopened rule conflicts with the first form and fits the second. The legacy fixture varieties remain separate.

Reproduce from the recorded revision with the bundled capture source available. Write a comparison file so the frozen expectation stays intact.

```sh
swift build
module_dir="$(swift build --show-bin-path)"
fixture_dir=Tests/LingvaKitTests/Fixtures/Schema25
capture_dir=.build/m05-v25/reproduce
mkdir -p "$capture_dir"
cp "$fixture_dir/CaptureSchema25.swift.txt" "$capture_dir/CaptureSchema25.swift"
swiftc -swift-version 6 -parse-as-library -I "$module_dir" -L "$module_dir" -lLingvaKit \
  "$capture_dir/CaptureSchema25.swift" -o "$capture_dir/CaptureSchema25"
"$capture_dir/CaptureSchema25" "$capture_dir/feature-rule-v25.json"
cmp "$capture_dir/feature-rule-v25.json" "$fixture_dir/feature-rule-v25.json"
shasum -a 256 "$capture_dir/feature-rule-v25.json"
```
