# can be used either for fatal errors or to print diagnostic messages to stderr
error()
{
	printf "%s: %s\n" "$PROGNAME" "$*" >&2
}
