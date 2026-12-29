/** Sizes of the sections, the same for all of them. */
enum SectionStyle {
    /** Space at the left and the right edge of a section, a heading and the summary. */
    static let inset = 20.0
    /** Space between the lines of a section. */
    static let lineGap = 12.0
    /** Space between the parts of one line. */
    static let columnGap = 16.0
    /** Space between two buttons. */
    static let buttonGap = 8.0
    /** Space above and below the title, inside the padding of the head. */
    static let titlePadding = 8.0
    static let headPadding = 12.0
    static let headHeight = 60.0
    static let detailsBottom = 20.0
    /** Space under the details when their last line holds a button. */
    static let buttonBottom = 12.0
    /** Extra space between the rows and the text next to them. */
    static let textGap = 4.0
    /** Space inside the box with the excluded rows, which reaches as far out of the lines of the section to keep the buttons in one column. */
    static let boxPadding = 12.0
    /** Space between two cards. */
    static let cardGap = 16.0
    /** Space between the box with the excluded rows and the other rows. */
    static let listGap = 24.0
    /** Space above and below the text beside a button. */
    static let buttonTextPadding = 8.0
}
