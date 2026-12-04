# Linux/macOS Steps for mpm Installation

## Step 1 - Ensure mpm 2026.4 or later

Create the working folder with `mkdir -p /tmp/mpm-YYYYMMDD-HHMMSS`. If `<user home>/Downloads/mpm` exists and `mpm --version` reports 2026.4 or later, reuse it. Step 4 uses `mpm list`, which older versions do not have. Otherwise print a progress message (`echo "Downloading mpm - this may take a few minutes..."`), use `curl -fL -o` to download mpm to `<user home>/Downloads/mpm`, and `chmod +x` to make it executable.

```sh
set -eu
working_folder="/tmp/mpm-YYYYMMDD-HHMMSS"
mkdir -p "$working_folder"
mpm_path="$HOME/Downloads/mpm"

# mpm 2026.4 or later is required: Step 4 uses "mpm list"
need_download=1
if [ -f "$mpm_path" ]; then
  version_text=$("$mpm_path" --version 2>&1 || true)
  major=$(printf '%s\n' "$version_text" | sed -n 's/^MATLAB Package Manager \([0-9]\{4\}\)\.\([0-9]\{1,\}\).*/\1/p' | head -n 1)
  minor=$(printf '%s\n' "$version_text" | sed -n 's/^MATLAB Package Manager \([0-9]\{4\}\)\.\([0-9]\{1,\}\).*/\2/p' | head -n 1)
  if [ -n "$major" ] && [ -n "$minor" ]; then
    if [ "$major" -gt 2026 ] || { [ "$major" -eq 2026 ] && [ "$minor" -ge 4 ]; }; then
      need_download=0
      echo "mpm $major.$minor already present at $mpm_path"
    else
      echo "mpm $major.$minor at $mpm_path is older than 2026.4 - downloading a new copy..."
    fi
  else
    echo "Could not read the mpm version at $mpm_path - downloading a new copy..."
  fi
fi

if [ "$need_download" -eq 1 ]; then
  echo "Downloading mpm - this may take a few minutes..."
  curl -fL -o "$mpm_path" "https://www.mathworks.com/mpm/glnxa64/mpm"  # Linux
  # macOS: curl -fL -o "$mpm_path" "https://www.mathworks.com/mpm/maca64/mpm"
  chmod +x "$mpm_path"
  echo "mpm downloaded to $mpm_path"
fi
```

## Step 2 - Download and edit the release input file

```sh
set -eu
release="R2025b"
working_folder="/tmp/mpm-YYYYMMDD-HHMMSS"
input_url="https://www.mathworks.com/content/dam/mathworks/mathworks-dot-com/products/mpm/mpm-input-${release,,}.txt"
input_file="${working_folder}/mpm_input_${release,,}.txt"

curl -fL -o "$input_file" "$input_url"

if [ ! -f "$input_file" ]; then
  echo "Input file was not downloaded: $input_file" >&2
  exit 1
fi

expected_destination="/usr/local/MATLAB/R2025b"
requested_products="product.MATLAB product.Simulink"

# Edit: set destinationFolder and add noJRE=true
sed -i'' "s|^#*\s*destinationFolder=.*|destinationFolder=$expected_destination|" "$input_file"
sed -i'' "/^destinationFolder=/a noJRE=true" "$input_file"

# Edit: add caller=agent after noJRE=true
sed -i'' "/^noJRE=true/a caller=agent" "$input_file"

# Edit: uncomment requested products
for product in $requested_products; do
  sed -i'' "s|^#\s*\(${product}\)\s*$|\1|" "$input_file"
done

# Verify: destinationFolder
destination_line=$(grep -E '^destinationFolder=' "$input_file" | tr -d '\r')
if [ "$destination_line" != "destinationFolder=$expected_destination" ]; then
  echo "destinationFolder mismatch: $destination_line" >&2
  exit 1
fi

# Verify: caller=agent line present
grep -qx 'caller=agent' "$input_file" || { echo "caller=agent line not found in $input_file" >&2; exit 1; }

# Verify: no unrequested products uncommented
uncommented_products=$(grep -E '^[[:space:]]*product\.' "$input_file" | tr -d '\r')
for line in $uncommented_products; do
  case " $requested_products " in
    *" $line "*) ;;
    *) echo "Unrequested product enabled: $line" >&2; exit 1 ;;
  esac
done

# Verify: all requested products are uncommented
for product in $requested_products; do
  grep -qx "$product" "$input_file" || { echo "Requested product not enabled: $product" >&2; exit 1; }
done
```

## Step 3 - Run the install command

When using `--inputfile`, pass no other mpm options — mpm rejects `--inputfile` combined with any other option. The caller value travels in the input file as the `caller=agent` line added in Step 2, not on the command line.

The `caller=agent` line uses the fixed value `agent` — it records only that an automation agent performed the install, not which one, so do not substitute an agent name or model. mpm records the value in its usage data (uppercased), so casing is not significant. The `caller=agent` line is a usage-data tag, not an installation setting, so it does not need to appear in the confirmation, plan, progress messages, or summary. If the user asks about it, explain that it marks the install as agent-initiated in mpm usage data and has no effect on what gets installed or where.

```sh
set -eu
MPM="$HOME/Downloads/mpm"
input_file="/tmp/mpm-YYYYMMDD-HHMMSS/mpm_input_r2025b.txt"

echo "Running: $MPM install --inputfile=\"$input_file\""
"$MPM" install --inputfile="$input_file"
```

Completion artifact: `<DESTINATION>/bin/matlab` (Linux) or `<DESTINATION>/Contents/MacOS/MATLAB` (macOS).

## Step 4 - Verify the requested items

After the completion artifact exists, verify each requested item with `mpm list`. Use the same product identifiers as in Step 2. Each identifier's display name is the identifier without the `product.` prefix, with underscores replaced by spaces. An item is verified only if `mpm list` shows that exact name. Do not read `prodcontents.json` files.

**Releases before R2020a:** `mpm list` does not support them. Skip this script and follow the "Releases before R2020a" rule in SKILL.md Step 4.

```sh
set -eu
MPM="$HOME/Downloads/mpm"
destination="/usr/local/MATLAB/R2025b"
requested_products="product.MATLAB product.Simulink"

echo "Running: $MPM list --matlabroot=\"$destination\""
list_output=$("$MPM" list --matlabroot="$destination" 2>&1) || {
  printf '%s\n' "$list_output"
  echo "mpm list failed" >&2
  exit 1
}
printf '%s\n' "$list_output"

if printf '%s\n' "$list_output" | grep -q 'No MathWorks products found'; then
  echo "mpm list found no MathWorks products in $destination" >&2
  exit 1
fi

# Item names are the lines between a dashed separator line and the next blank line
listed=$(printf '%s\n' "$list_output" | tr -d '\r' | awk '
  /^[[:space:]]*----------/ { inlist = 1; next }
  /^[[:space:]]*$/          { inlist = 0; next }
  inlist { sub(/^[[:space:]]+/, ""); sub(/[[:space:]]+$/, ""); print }
')
if [ -z "$listed" ]; then
  echo "Could not read any installed items from the mpm list output" >&2
  exit 1
fi

missing=""
for product in $requested_products; do
  name=$(printf '%s\n' "$product" | sed 's/^product\.//; s/_/ /g')
  if printf '%s\n' "$listed" | grep -qxF "$name"; then
    echo "Verified: $name"
  else
    echo "Not found: $name"
    missing="$missing $name;"
  fi
done
if [ -n "$missing" ]; then
  echo "Requested items not installed:$missing" >&2
  exit 1
fi
echo "All requested items verified."
```

The script prints the `mpm list` output, then **Verified** or **Not found** for each requested item. It fails if `mpm list` returns an error, reports no products, or prints output it cannot read.

----

Copyright 2026 The MathWorks, Inc.

----

