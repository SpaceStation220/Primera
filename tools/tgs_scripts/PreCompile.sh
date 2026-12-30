#!/bin/bash

./InstallDeps.sh

set -e
set -x

#load dep exports
#need to switch to game dir for Dockerfile weirdness
original_dir=$PWD
cd "$1"
. dependencies.sh
cd "$original_dir"

NEED_BUN_INSTALL=0
if [ -x "$HOME/.bun/bin/bun" ]; then
	export PATH="$HOME/.bun/bin:$PATH"
fi

# If Bun is not present or older than BUN_VERSION, install using the official installer.
if ! command -v bun >/dev/null 2>&1; then
	NEED_BUN_INSTALL=1
else
	INSTALLED_BUN_VERSION=$(bun --version)
	if [ "$(printf '%s\n' "$BUN_VERSION" "$INSTALLED_BUN_VERSION" | sort -V | head -n1)" != "$BUN_VERSION" ]; then
		NEED_BUN_INSTALL=1
	fi
fi

if [ "$NEED_BUN_INSTALL" = "1" ]; then
	echo "Installing Bun $BUN_VERSION..."
	curl --proto '=https' --tlsv1.2 -fsSL https://bun.sh/install | bash -s "bun-v$BUN_VERSION"

	if [ -x "$HOME/.bun/bin/bun" ]; then
		export PATH="$HOME/.bun/bin:$PATH"
	else
		echo "ERROR: Bun installation failed; $HOME/.bun/bin/bun not found"
		exit 1
	fi
fi

INSTALLED_BUN_VERSION=$(bun --version)

echo "Using bun $INSTALLED_BUN_VERSION (minimum required: $BUN_VERSION)"

# update rust-g
if [ ! -d "rust-g" ]; then
	echo "Cloning rust-g..."
	git clone https://github.com/tgstation/rust-g
	cd rust-g
	~/.cargo/bin/rustup target add i686-unknown-linux-gnu
else
	echo "Fetching rust-g..."
	cd rust-g
	git fetch
	~/.cargo/bin/rustup target add i686-unknown-linux-gnu
fi

echo "Deploying rust-g..."
git checkout "$RUST_G_VERSION"
env PKG_CONFIG_ALLOW_CROSS=1 ~/.cargo/bin/cargo build --ignore-rust-version --release --target=i686-unknown-linux-gnu
cp -f target/i686-unknown-linux-gnu/release/librust_g.so "$1/librust_g.so"
cd ..

# update rust-utils
if [ ! -d "rust-utils" ]; then
	echo "Cloning rust-utils..."
	git clone https://github.com/ss220club/rust-utils
	cd rust-utils
	~/.cargo/bin/rustup target add i686-unknown-linux-gnu
else
	echo "Fetching rust-utils..."
	cd rust-utils
	git fetch
	~/.cargo/bin/rustup target add i686-unknown-linux-gnu
fi

echo "Deploying rust utils..."
git checkout "$RUST_UTILS_VERSION"
env PKG_CONFIG_ALLOW_CROSS=1 ~/.cargo/bin/cargo build --ignore-rust-version --release --target=i686-unknown-linux-gnu
mv target/i686-unknown-linux-gnu/release/librust_utils.so "$1/librust_utils.so"
cd ..
cd "$original_dir"

# Use the same pinned DreamLuau release binary as the integration tests.
echo "Deploying DreamLuau $DREAMLUAU_VERSION..."
dreamluau_tmp=$(mktemp "$1/.libdreamluau.so.XXXXXX")
if ! { curl -fLsS --retry 3 -o "$dreamluau_tmp" \
		"https://github.com/$DREAMLUAU_REPO/releases/download/$DREAMLUAU_VERSION/libdreamluau.so" \
		&& chmod 755 "$dreamluau_tmp" \
		&& mv -f -- "$dreamluau_tmp" "$1/libdreamluau.so"; }; then
	rm -f -- "$dreamluau_tmp"
	exit 1
fi

# Deploy optional byond-speedups runtime library when configured.
# Failures here warn and remove incompatible artifacts instead of failing the build.
byond_runtime_tag="${BYOND_RUNTIME_VERSION:-}"
if [ "$byond_runtime_tag" = "auto" ]; then
	if [ -n "${BYOND_MAJOR:-}" ] && [ -n "${BYOND_MINOR:-}" ]; then
		byond_runtime_tag="byond-${BYOND_MAJOR}.${BYOND_MINOR}"
	else
		byond_runtime_tag=""
	fi
fi
if [ -n "${BYOND_RUNTIME_REPO:-}" ] && [ -n "$byond_runtime_tag" ]; then
	echo "Deploying byond-speedups from $BYOND_RUNTIME_REPO ($byond_runtime_tag)..."
	speedups_tmp=$(mktemp "$1/.libbyond_speedups.so.XXXXXX")
	sums_tmp=$(mktemp "$1/.byond-runtime.SHA256SUMS.XXXXXX")
	release_base="https://github.com/$BYOND_RUNTIME_REPO/releases/download/$byond_runtime_tag"
	verify_ok=1
	if curl -fLsS --retry 3 --connect-timeout 15 --max-time 60 -o "$speedups_tmp" "$release_base/libbyond_speedups.so" \
			&& chmod 755 "$speedups_tmp"; then
		if command -v sha256sum >/dev/null 2>&1; then
			sha_tool="sha256sum"
		elif command -v shasum >/dev/null 2>&1; then
			sha_tool="shasum"
		elif command -v openssl >/dev/null 2>&1; then
			sha_tool="openssl"
		else
			sha_tool=""
		fi
		if [ -z "$sha_tool" ]; then
			echo "WARNING: No SHA-256 tool (sha256sum/shasum/openssl) available; disabling libbyond_speedups.so."
			verify_ok=0
		elif curl -fLsS --retry 3 --connect-timeout 15 --max-time 60 -o "$sums_tmp" "$release_base/SHA256SUMS"; then
			expected_sha=$(awk '$2 == "libbyond_speedups.so" { print $1; exit }' "$sums_tmp")
			case "$sha_tool" in
				sha256sum) actual_sha=$(sha256sum "$speedups_tmp" | awk '{ print $1 }') ;;
				shasum) actual_sha=$(shasum -a 256 "$speedups_tmp" | awk '{ print $1 }') ;;
				openssl) actual_sha=$(openssl dgst -sha256 "$speedups_tmp" | awk '{ print $NF }') ;;
			esac
			if [ -z "$expected_sha" ] || [ "$actual_sha" != "$expected_sha" ]; then
				echo "WARNING: libbyond_speedups.so SHA256 mismatch (expected ${expected_sha:-missing}, got $actual_sha); disabling."
				verify_ok=0
			fi
		else
			echo "WARNING: Failed to download SHA256SUMS ($BYOND_RUNTIME_REPO @ $byond_runtime_tag); disabling."
			verify_ok=0
		fi
		if [ "$verify_ok" -eq 1 ] && command -v ldd >/dev/null 2>&1; then
			ldd_rc=0
			ldd_out=$(ldd "$speedups_tmp" 2>&1) || ldd_rc=$?
			if [ "$ldd_rc" -ne 0 ] || printf '%s\n' "$ldd_out" | grep -Eq "not found|not a dynamic executable"; then
				echo "WARNING: libbyond_speedups.so failed ldd check on this host; disabling."
				printf '%s\n' "$ldd_out"
				verify_ok=0
			fi
		fi
		if [ "$verify_ok" -eq 1 ]; then
			mv -f -- "$speedups_tmp" "$1/libbyond_speedups.so"
		else
			rm -f -- "$speedups_tmp" "$1/libbyond_speedups.so"
		fi
	else
		echo "WARNING: Failed to download libbyond_speedups.so ($BYOND_RUNTIME_REPO @ $byond_runtime_tag); continuing without it."
		rm -f -- "$speedups_tmp" "$1/libbyond_speedups.so"
	fi
	rm -f -- "$sums_tmp"
else
	echo "BYOND_RUNTIME_REPO / BYOND_RUNTIME_VERSION not set; skipping byond-speedups download."
fi

if [ -f "$1/config/byond-runtime.toml" ]; then
	cp -f -- "$1/config/byond-runtime.toml" "$1/byond-runtime.toml"
fi

# compile tgui
echo "Compiling tgui..."
cd "$1"
env TG_BOOTSTRAP_CACHE="$original_dir" CBT_BUILD_MODE="TGS" tools/bootstrap/javascript.sh tools/build/build.ts
