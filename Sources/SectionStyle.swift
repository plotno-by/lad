/** Sizes of the sections, the same for all of them. */
enum SectionStyle {
    /** Space at the left and the right edge of a section, and the shift of the items of a row. */
    static let inset = 24.0
    /** Space above and below a section. It equals the space beside a card, because a card reaches out of the lines. */
    static let verticalInset = 12.0
    /** Smallest height of a line, which is the height of a button. It keeps the first line of every section on one axis. */
    static let lineHeight = 36.0
    /** Space between two lines and between two cards. */
    static let lineGap = 12.0
    /** Space above and below a text, which gives a line of text the height of a button. */
    static let textPadding = 8.0
    /** Space between the parts of one line. */
    static let columnGap = 16.0
    /** Space between two buttons. */
    static let buttonGap = 8.0
    /** Space inside a card, which reaches as far out of the lines of the section to keep the texts and the buttons in one column. */
    static let boxPadding = 12.0
}
