# Double the leading indentation of each line: n spaces -> (n/2)*4 + n%2.
#
# This reproduces the second half of the spotless <java> pipeline in
# wmf-jvm-parent-pom, which chains two <indent> steps after
# google-java-format:
#
#   <indent><tabs>true</tabs><spacesPerTab>2</spacesPerTab></indent>
#   <indent><spaces>true</spaces><spacesPerTab>4</spacesPerTab></indent>
#
# i.e. leading whitespace is folded into tabs at 2 spaces per tab, then
# unfolded back to spaces at 4 per tab. The net effect is to turn
# google-java-format's GOOGLE style (indent 2, continuation 4) into
# indent 4 / continuation 8. The odd remainder is carried through so that
# the single-space alignment of javadoc continuation lines (" *") survives.
{
    first = match($0, /[^ ]/)
    if (first == 0) {
        # Blank or space-only line. Emit it empty rather than doubling the
        # run of spaces, which checkstyle's trailing-whitespace
        # RegexpSingleline would flag.
        print ""
        next
    }
    spaces = first - 1
    printf "%*s%s\n", int(spaces / 2) * 4 + (spaces % 2), "", substr($0, first)
}
