#!/bin/bash
# Downloads the Icinga Web 2 modules listed below, each pinned to an exact commit,
# into the current directory (laid out to be copied over /usr/share).
#
# To add a module or update what is used, edit the list in MODULES below. You
# must use the full commit hash, not the short one. The latest commit for a repo
# can be found with the following command:
#   git ls-remote <repo-url> HEAD
set -euo pipefail

# Every module is extracted into a subdirectory of this path
MODULES_DIR="icingaweb2/modules"

# One module per line: <module directory name> <git repo URL> <full commit hash>
MODULES=(
	"graphite                     https://github.com/Icinga/icingaweb2-module-graphite.git                         f948d36c7b36851ca8139d1b9a87e2e387ae3fa3"
	"pdfexport                    https://github.com/Icinga/icingaweb2-module-pdfexport.git                        b11e4e04a553664c8f503d49637c4b2453cf67af"
	"sso                          https://github.com/Icinga/icinga-sso-web.git                                     27571094f7ee359c4a45e478f8182da74db4b18a"
	"extragroups                  https://github.com/Thomas-Gelf/icingaweb2-module-extragroups.git                 b11e533e18673472606a8010d79ab331ee9f9c71"
	"perfdatagraphs               https://github.com/NETWAYS/icingaweb2-module-perfdatagraphs.git                  e96132dbcb28b3b86051f48d9f677e45357ad8d8"
	"perfdatagraphsgraphite       https://github.com/NETWAYS/icingaweb2-module-perfdatagraphs-graphite.git         ec2e95b39d3169b4b4cbf64003403eb201627ec7"
	"perfdatagraphsinfluxdbv1     https://github.com/NETWAYS/icingaweb2-module-perfdatagraphs-influxdbv1.git       14c8cf53c60dadae9b6be4450ae10e6f74cbdf87"
	"perfdatagraphsinfluxdbv2     https://github.com/NETWAYS/icingaweb2-module-perfdatagraphs-influxdbv2.git       60f192b25fefa2996dc49dbddc2cf50de2d565ff"
	"perfdatagraphselasticsearch  https://github.com/NETWAYS/icingaweb2-module-perfdatagraphs-elasticsearch.git    986eb2031ea7dce7f6cf703770d0b8f028220331"
)

# Fetch a single commit (no history) and extract its files into MODULES_DIR/<name>.
fetch_module() {
	local name="$1" url="$2" commit="$3"
	local dest="${MODULES_DIR}/${name}"

	if [[ ! "${commit}" =~ ^[0-9a-f]{40}$ ]]; then
		echo "ERROR: ${dest}: commit must be a full 40-character hash, got '${commit}'" >&2
		exit 1
	fi

	echo "==> ${dest} @ ${commit:0:12} (${url})"

	local tmp
	tmp="$(mktemp -d)"
	git -C "${tmp}" init --quiet --bare
	git -C "${tmp}" fetch --quiet --depth 1 "${url}" "${commit}"
	mkdir -p "${dest}"
	git -C "${tmp}" archive "${commit}" | tar -x -C "${dest}"
	rm -rf "${tmp}"
}

for entry in "${MODULES[@]}"; do
	# shellcheck disable=SC2086 # split the entry into its three fields
	fetch_module ${entry}
done
