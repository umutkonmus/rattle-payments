.PHONY: check verify mutation playground

check:
	python3 tests/reference.py
	bash -n verify.sh
	bash -n tests/mutation.sh

verify: check
	bash verify.sh

mutation:
	bash tests/mutation.sh

playground:
	bash verify.sh --playground
	bash tests/mutation.sh --playground
