/** Look of a section: its sizes and the variants of its parts. */
struct SectionStyle {
    /** Space at the left and the right edge of a section, a heading and the summary. */
    static let inset = 20.0
    /** Space between the lines of a section. */
    static let lineGap = 12.0
    /** Space between the parts of one line. */
    static let columnGap = 16.0

    /** Space above and below the title, inside the padding of the head. */
    let titlePadding: Double
    let headPadding: Double
    let headHeight: Double
    let detailsTop: Double
    let detailsBottom: Double
    /** Space under the details when their last line holds a button. */
    let buttonBottom: Double
    /** Extra space between the rows and the text next to them. */
    let textGap: Double
    /** Space above and below the text beside a button. */
    let buttonTextPadding: Double
    /** Fills the button of the section. */
    let isButtonTinted: Bool
    /** Shows the text before the first check under the head, otherwise under the title. */
    let isIntroInDetails: Bool
    /** Draws the advice with a mark. */
    let isAdviceMarked: Bool
    /** Draws the values with digits of equal width. */
    let hasEqualDigits: Bool
    /** Colors the values that an advice is about. */
    let isAdviceInValues: Bool

    /** Look of a section that is always open. */
    private static let fixed = SectionStyle(
        titlePadding: 8, headPadding: 12, headHeight: 60, detailsTop: 0, detailsBottom: 20, buttonBottom: 12, textGap: 4, buttonTextPadding: 8,
        isButtonTinted: true, isIntroInDetails: true, isAdviceMarked: true, hasEqualDigits: false, isAdviceInValues: true)

    /** Look of a section that opens and closes. */
    private static let folding = SectionStyle(
        titlePadding: 4, headPadding: 8, headHeight: 52, detailsTop: 8, detailsBottom: 16, buttonBottom: 16, textGap: 0, buttonTextPadding: 0,
        isButtonTinted: false, isIntroInDetails: false, isAdviceMarked: false, hasEqualDigits: true, isAdviceInValues: false)

    /** Returns the look of a section. */
    static func of(_ kind: SectionKind) -> SectionStyle {
        kind.isFixed ? fixed : folding
    }
}
