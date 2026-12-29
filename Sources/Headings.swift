/**
 * @see https://developer.apple.com/documentation/foundation/date/formatstyle
 */
import SwiftUI

/** Formats the time of a day in the current language. */
func clock(_ date: Date) -> String {
    date.formatted(Date.FormatStyle(date: .omitted, time: .shortened, locale: Language.current.locale))
}

/** Time of the last check, after the result of the last cleaning. */
struct CheckTime: View {
    let date: Date?
    var cleaned: (date: Date, size: Int64)?

    var body: some View {
        if let date {
            Note(text: cleaning + tr("Checked at \(clock(date))", "Праверана ў \(clock(date))", "Проверено в \(clock(date))"), size: 12)
        }
    }
}

extension CheckTime {
    /** Result of the last cleaning with its time, or its day when it was not today. */
    private var cleaning: String {
        guard let cleaned else {
            return ""
        }
        let isToday = Calendar.current.isDateInToday(cleaned.date)
        let time = isToday ? tr("at ", "у ", "в ") + clock(cleaned.date) : cleaned.date.formatted(.dateTime.day().month().locale(Language.current.locale))
        return tr("Cleaned \(formatSize(cleaned.size)) \(time) · ", "Ачышчана \(formatSize(cleaned.size)) \(time) · ", "Очищено \(formatSize(cleaned.size)) \(time) · ")
    }
}

/** Heading of a group of panels, with the time of its last check. */
struct GroupHeading: View {
    let title: String
    var time: CheckTime?

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 16) {
            Text(title).typography(18, .semibold).accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            time
        }
        .padding(.horizontal, SectionStyle.inset)
        .padding(.bottom, 12)
    }
}

/** Strip across a panel with the name of the sections under it. */
struct PanelDivider: View {
    let title: String

    var body: some View {
        Text(title).typography(16, .semibold).accessibilityAddTraits(.isHeader)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, SectionStyle.inset)
            .padding(.top, 24)
            .padding(.bottom, 12)
            .background(Palette.background)
            .overlay(alignment: .top) { Palette.border.frame(height: 1) }
            .overlay(alignment: .bottom) { Palette.border.frame(height: 1) }
    }
}

/** Title of a row with its state at the right edge. */
struct TitleLine<Accessory: View>: View {
    let title: String
    let state: String
    /** Mark of the state, nil when the state only informs. */
    var mark: Mark?
    var color = Palette.text
    /** Draws the state with digits of equal width. */
    var hasEqualDigits = false
    /** Content right after the title. */
    @ViewBuilder let accessory: Accessory

    var body: some View {
        HStack(spacing: 0) {
            HStack(spacing: 8) {
                Text(title).typography(14, .semibold)
                accessory
            }
            .layoutPriority(1)
            Spacer(minLength: SectionStyle.columnGap)
            HStack(spacing: 8) {
                mark
                ValueText(text: state, color: color, hasEqualDigits: hasEqualDigits).multilineTextAlignment(.trailing)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}
