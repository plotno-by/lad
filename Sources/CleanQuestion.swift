/**
 * @see https://github.com/momenbasel/PureMac/blob/453a7568f64d0987dfdd44c3d1c945f36fb1800e/PureMac/Views/Components/CleanupReviewSheet.swift
 */
import SwiftUI

/** Name of a kind of files and its size. */
private struct PartLabel: View {
    let part: CleanPart
    var amount: String?

    var body: some View {
        HStack(spacing: 16) {
            Text(part.title).typography(14, .medium)
            Spacer(minLength: 0)
            if let amount {
                Text(amount).typography(14).monospacedDigit().fixedSize()
            }
        }
        .frame(height: 32)
    }
}

/** Title, text, list and buttons of a question. */
private struct ListQuestion<Content: View, Confirmation: View>: View {
    @ObservedObject var model: Model
    let title: String
    var message = ""
    @ViewBuilder let list: () -> Content
    @ViewBuilder let confirmation: () -> Confirmation

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            VStack(alignment: .leading, spacing: 8) {
                Text(title).typography(18, .semibold).accessibilityAddTraits(.isHeader)
                if !message.isEmpty {
                    Note(text: message)
                }
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(alignment: .leading, spacing: 0, content: list)
            HStack(spacing: 8) {
                Spacer(minLength: 0)
                Button(tr("Cancel", "Скасаваць", "Отмена")) { model.question = nil }
                    .buttonStyle(ControlStyle(isQuiet: true)).keyboardShortcut(.cancelAction)
                confirmation()
            }
        }
        .padding(24)
        .frame(width: 448, alignment: .leading)
        .foregroundStyle(Palette.text)
        .background(Palette.card)
    }
}

/** Question before the cleaning, in which the user marks what to delete. */
struct CleanQuestion: View {
    @ObservedObject var model: Model
    private var chosen = State(initialValue: CleanPart.standard)

    init(model: Model) {
        self.model = model
    }

    /** Marked kinds that have something to clean. */
    private var parts: Set<CleanPart> {
        chosen.wrappedValue.filter(model.isAvailable)
    }

    private var isReady: Bool {
        !parts.isEmpty && !parts.contains(where: model.isCounting) && !model.isCleaning
    }

    var body: some View {
        ListQuestion(
            model: model, title: tr("Clean now?", "Ачысціць зараз?", "Очистить сейчас?")
        ) {
            ForEach(CleanPart.allCases) { part in
                Toggle(isOn: Binding(get: { chosen.wrappedValue.contains(part) }, set: { mark(part, $0) })) {
                    PartLabel(part: part, amount: model.amount(part))
                }
                .toggleStyle(CheckboxStyle())
                .disabled(!model.isAvailable(part))
                .opacity(model.isAvailable(part) ? 1 : 0.5)
            }
        } confirmation: {
            Button(tr("Clean", "Ачысціць", "Очистить")) {
                let order = model.order(parts)
                model.question = nil
                model.startCleaning(order)
            }
            .buttonStyle(ControlStyle(isDanger: true))
            .disabled(!isReady)
            .opacity(isReady ? 1 : 0.5)
        }
    }

    /** Marks a kind and looks for its files when nobody has done it yet. */
    private func mark(_ part: CleanPart, _ isOn: Bool) {
        if isOn {
            chosen.wrappedValue.insert(part)
            if model.reports[part.section] == nil {
                model.load(part.section)
            }
        } else {
            chosen.wrappedValue.remove(part)
        }
    }
}

/** Question before the automatic cleaning, with the list of what it deletes. */
struct AutoCleanQuestion: View {
    @ObservedObject var model: Model
    let rule: Schedule

    private var message: String {
        rule == .daily
            ? tr("\(appName) will start with the Mac and delete this every day without asking:", "\(appName) будзе запускацца разам з Mac і штодня без пытанняў выдаляць:", "\(appName) будет запускаться вместе с Mac и ежедневно без вопросов удалять:")
            : tr("\(appName) will start with the Mac and delete this without asking when the Mac is idle for 10 minutes:", "\(appName) будзе запускацца разам з Mac і пасля 10 хвілін прастою без пытанняў выдаляць:", "\(appName) будет запускаться вместе с Mac и после 10 минут простоя без вопросов удалять:")
    }

    var body: some View {
        ListQuestion(model: model, title: tr("Turn on Auto-clean?", "Уключыць аўтаачыстку?", "Включить автоочистку?"), message: message) {
            ForEach(CleanPart.allCases.filter(CleanPart.standard.contains)) { PartLabel(part: $0) }
        } confirmation: {
            Button(tr("Turn on", "Уключыць", "Включить")) {
                model.question = nil
                model.allowBackground(rule)
            }
            .buttonStyle(ControlStyle(isAccent: true)).keyboardShortcut(.defaultAction)
        }
    }
}
