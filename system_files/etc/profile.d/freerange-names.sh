# Let US English sessions find our app names (see build_files/names.py)
case "${LANG:-}" in en_US*) [ -n "${LANGUAGE:-}" ] || export LANGUAGE=en_US@names:en_US ;; esac
