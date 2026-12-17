import SwiftUI
import UIKit
import AudioToolbox

// MARK: - التخزين

final class Store: ObservableObject {
    @Published var favorites: Set<String> { didSet { save(favorites, "favorites") } }
    @Published var wrongIDs: Set<String> { didSet { save(wrongIDs, "wrongIDs") } }
    @Published var notes: [String: String] { didSet { saveNotes() } }
    @Published var bestScore: Int { didSet { UserDefaults.standard.set(bestScore, forKey: "bestScore") } }

    init() {
        favorites = Set(UserDefaults.standard.stringArray(forKey: "favorites") ?? [])
        wrongIDs = Set(UserDefaults.standard.stringArray(forKey: "wrongIDs") ?? [])
        notes = (UserDefaults.standard.dictionary(forKey: "notes") as? [String: String]) ?? [:]
        bestScore = UserDefaults.standard.integer(forKey: "bestScore")
    }
    private func save(_ set: Set<String>, _ key: String) {
        UserDefaults.standard.set(Array(set), forKey: key)
    }
    private func saveNotes() {
        UserDefaults.standard.set(notes, forKey: "notes")
    }
}

func announce(_ text: String) {
    UIAccessibility.post(notification: .announcement, argument: text)
}

func feedback(correct: Bool, sound: Bool, haptics: Bool) {
    if haptics {
        UINotificationFeedbackGenerator().notificationOccurred(correct ? .success : .error)
    }
    if sound {
        AudioServicesPlaySystemSound(correct ? 1057 : 1053)
    }
}

// MARK: - الشاشة الرئيسية

struct ContentView: View {
    @StateObject private var store = Store()
    var body: some View {
        TabView {
            LessonsView(store: store)
                .tabItem { Label("الدروس", systemImage: "book") }
            QuizView(store: store)
                .tabItem { Label("الاختبار", systemImage: "questionmark.circle") }
            LibraryView(store: store)
                .tabItem { Label("مكتبتي", systemImage: "bookmark") }
            SettingsView(store: store)
                .tabItem { Label("الإعدادات", systemImage: "gearshape") }
        }
    }
}

// MARK: - الدروس

struct LessonsView: View {
    @ObservedObject var store: Store
    @State private var search = ""
    var filtered: [Lesson] {
        if search.isEmpty { return lessons }
        return lessons.filter { $0.title.contains(search) || $0.category.contains(search) || $0.problem.contains(search) }
    }
    var body: some View {
        NavigationStack {
            List(filtered) { lesson in
                NavigationLink {
                    LessonDetail(store: store, lesson: lesson)
                } label: {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(lesson.title).font(.headline)
                        Text(lesson.category).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
                .accessibilityHint("اضغط مرتين لفتح الدرس")
            }
            .navigationTitle("مرجع الوصول")
            .searchable(text: $search, prompt: "ابحث في الدروس")
        }
    }
}

struct LessonDetail: View {
    @ObservedObject var store: Store
    let lesson: Lesson
    @State private var note: String = ""
    var isFavorite: Bool { store.favorites.contains(lesson.id) }
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                section("المشكلة", lesson.problem)
                section("كيف تظهر لقارئ الشاشة", lesson.howItSounds)
                DemoView(lessonID: lesson.id)
                section("الحل", lesson.solution)
                VStack(alignment: .leading, spacing: 8) {
                    Text("مثال كود").font(.headline).accessibilityAddTraits(.isHeader)
                    Text(lesson.code)
                        .font(.system(.body, design: .monospaced))
                        .environment(\.layoutDirection, .leftToRight)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                section("المعيار المرتبط", lesson.wcag)
                VStack(alignment: .leading, spacing: 8) {
                    Text("ملاحظتي").font(.headline).accessibilityAddTraits(.isHeader)
                    TextEditor(text: $note)
                        .frame(minHeight: 90)
                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(.secondary))
                        .accessibilityLabel("ملاحظتي على هذا الدرس")
                    Button("حفظ الملاحظة") {
                        store.notes[lesson.id] = note
                        announce("حُفظت الملاحظة")
                    }
                }
            }
            .padding()
        }
        .navigationTitle(lesson.title)
        .toolbar {
            Button {
                if isFavorite { store.favorites.remove(lesson.id) } else { store.favorites.insert(lesson.id) }
                announce(isFavorite ? "أُضيف إلى المفضلة" : "أُزيل من المفضلة")
            } label: {
                Image(systemName: isFavorite ? "star.fill" : "star")
            }
            .accessibilityLabel(isFavorite ? "إزالة من المفضلة" : "إضافة إلى المفضلة")
        }
        .onAppear { note = store.notes[lesson.id] ?? "" }
    }
    func section(_ title: String, _ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Text(text)
        }
    }
}

// MARK: - أمثلة حية معطوبة ومصححة

struct DemoView: View {
    let lessonID: String
    @State private var counter = 0
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("جرّب بنفسك").font(.headline).accessibilityAddTraits(.isHeader)
            Text("المثال المعطوب مقصود للتجربة، قارنه بالمصحح بعده.")
                .font(.subheadline).foregroundStyle(.secondary)
            demo
        }
        .padding()
        .background(RoundedRectangle(cornerRadius: 12).fill(Color.secondary.opacity(0.12)))
    }
    @ViewBuilder var demo: some View {
        switch lessonID {
        case "unlabeled-button":
            HStack(spacing: 40) {
                VStack {
                    Button { announce("ضغطت الزر المعطوب") } label: { Image(systemName: "trash").font(.title) }
                    Text("معطوب").font(.caption)
                }
                VStack {
                    Button { announce("ضغطت حذف العنصر") } label: { Image(systemName: "trash").font(.title) }
                        .accessibilityLabel("حذف العنصر")
                    Text("مصحح").font(.caption)
                }
            }
        case "vague-label":
            VStack(alignment: .leading, spacing: 10) {
                Button("المزيد") { announce("رابط معطوب") }
                Button("المزيد عن دورة إمكانية الوصول") { announce("رابط مصحح") }
            }
        case "combined-elements":
            VStack(alignment: .leading, spacing: 10) {
                VStack(alignment: .leading) {
                    Text("سماعات لاسلكية")
                    Text("السعر 199 ريالاً")
                    Button("شراء السماعات") { announce("شراء") }
                }
                .accessibilityElement(children: .combine)
                Text("فوق: بطاقة مدمجة يضيع فيها الزر. تحت: نص مجمع وزر مستقل.")
                    .font(.caption)
                VStack(alignment: .leading) {
                    VStack(alignment: .leading) {
                        Text("سماعات لاسلكية")
                        Text("السعر 199 ريالاً")
                    }
                    .accessibilityElement(children: .combine)
                    Button("شراء السماعات") { announce("شراء") }
                }
            }
        case "missing-trait":
            VStack(alignment: .leading, spacing: 10) {
                Text("فتح التفاصيل")
                    .foregroundStyle(.blue)
                    .onTapGesture { announce("عنصر معطوب") }
                Text("فتح التفاصيل")
                    .foregroundStyle(.blue)
                    .onTapGesture { announce("عنصر مصحح") }
                    .accessibilityAddTraits(.isButton)
            }
        case "missing-hint-value":
            VStack(alignment: .leading, spacing: 10) {
                Button("زد العداد") { counter += 1 }
                Button("زد العداد مع إعلان القيمة") {
                    counter += 1
                    announce("العداد الآن \(counter)")
                }
                .accessibilityValue("العداد الحالي \(counter)")
                .accessibilityHint("اضغط مرتين لزيادة العداد وإعلان قيمته")
            }
        case "small-target":
            HStack(spacing: 40) {
                VStack {
                    Button { announce("زر صغير") } label: { Image(systemName: "xmark").font(.caption2) }
                    Text("معطوب").font(.caption)
                }
                VStack {
                    Button { announce("زر كبير الهدف") } label: {
                        Image(systemName: "xmark").font(.caption2)
                            .frame(width: 44, height: 44)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("إغلاق")
                    Text("مصحح").font(.caption)
                }
            }
        default:
            EmptyView()
        }
    }
}

// MARK: - الاختبار

struct QuizView: View {
    @ObservedObject var store: Store
    @AppStorage("quizCount") private var quizCount = 12
    @AppStorage("soundOn") private var soundOn = true
    @AppStorage("hapticsOn") private var hapticsOn = true
    @State private var deck: [Question] = []
    @State private var index = 0
    @State private var score = 0
    @State private var picked: Int? = nil
    @State private var finished = false

    var body: some View {
        NavigationStack {
            VStack(spacing: 20) {
                if deck.isEmpty {
                    Text("اختبر نفسك في مشاكل إمكانية الوصول")
                        .font(.title3).multilineTextAlignment(.center)
                        .accessibilityAddTraits(.isHeader)
                    Text("أفضل نتيجة سابقة: \(store.bestScore)")
                    Button("ابدأ الاختبار") { start() }
                        .buttonStyle(.borderedProminent)
                } else if finished {
                    Text("انتهى الاختبار").font(.title2).accessibilityAddTraits(.isHeader)
                    Text("نتيجتك: \(score) من \(deck.count)")
                        .font(.title3)
                    ShareLink(item: "نتيجتي في اختبار مرجع الوصول: \(score) من \(deck.count)") {
                        Label("مشاركة النتيجة", systemImage: "square.and.arrow.up")
                    }
                    Button("اختبار جديد") { start() }
                        .buttonStyle(.borderedProminent)
                } else {
                    let q = deck[index]
                    Text("السؤال \(index + 1) من \(deck.count) - \(q.category)")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text(q.text).font(.title3)
                        .accessibilityAddTraits(.isHeader)
                    ForEach(q.options.indices, id: \.self) { i in
                        Button {
                            pick(i, q)
                        } label: {
                            HStack {
                                Text(q.options[i])
                                Spacer()
                                if picked != nil && i == q.correctIndex {
                                    Image(systemName: "checkmark.circle.fill")
                                } else if picked == i {
                                    Image(systemName: "xmark.circle.fill")
                                }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding()
                            .background(RoundedRectangle(cornerRadius: 10).fill(Color.secondary.opacity(0.12)))
                        }
                        .disabled(picked != nil)
                        .accessibilityLabel(optionLabel(i, q))
                    }
                    if picked != nil {
                        Text(picked == q.correctIndex ? "إجابة صحيحة. \(q.explanation)" : "إجابة خاطئة. \(q.explanation)")
                            .padding()
                        Button(index + 1 == deck.count ? "عرض النتيجة" : "السؤال التالي") { next() }
                            .buttonStyle(.borderedProminent)
                    }
                }
            }
            .padding()
            .navigationTitle("الاختبار")
        }
    }

    func optionLabel(_ i: Int, _ q: Question) -> String {
        if picked == nil { return q.options[i] }
        if i == q.correctIndex { return q.options[i] + "، الإجابة الصحيحة" }
        if i == picked { return q.options[i] + "، إجابتك الخاطئة" }
        return q.options[i]
    }
    func start() {
        deck = Array(questions.shuffled().prefix(min(quizCount, questions.count)))
        index = 0; score = 0; picked = nil; finished = false
        announce("بدأ الاختبار، \(deck.count) أسئلة")
    }
    func pick(_ i: Int, _ q: Question) {
        picked = i
        let ok = i == q.correctIndex
        if ok {
            score += 1
            store.wrongIDs.remove(q.id)
        } else {
            store.wrongIDs.insert(q.id)
        }
        feedback(correct: ok, sound: soundOn, haptics: hapticsOn)
        announce(ok ? "إجابة صحيحة. \(q.explanation)" : "إجابة خاطئة. \(q.explanation)")
    }
    func next() {
        if index + 1 == deck.count {
            finished = true
            if score > store.bestScore { store.bestScore = score }
            announce("انتهى الاختبار. نتيجتك \(score) من \(deck.count)")
        } else {
            index += 1
            picked = nil
        }
    }
}

// MARK: - مكتبتي

struct LibraryView: View {
    @ObservedObject var store: Store
    var body: some View {
        NavigationStack {
            List {
                Section("دروسي المفضلة") {
                    let favs = lessons.filter { store.favorites.contains($0.id) }
                    if favs.isEmpty {
                        Text("لا دروس مفضلة بعد. افتح أي درس واضغط النجمة.")
                    } else {
                        ForEach(favs) { lesson in
                            NavigationLink(lesson.title) { LessonDetail(store: store, lesson: lesson) }
                        }
                    }
                }
                Section("أسئلة أخطأت فيها") {
                    let wrong = questions.filter { store.wrongIDs.contains($0.id) }
                    if wrong.isEmpty {
                        Text("لا أخطاء محفوظة. أحسنت، أو لم تبدأ الاختبار بعد.")
                    } else {
                        ForEach(wrong) { q in
                            VStack(alignment: .leading, spacing: 6) {
                                Text(q.text).font(.headline)
                                Text("الإجابة الصحيحة: \(q.options[q.correctIndex])")
                                Text(q.explanation).font(.subheadline).foregroundStyle(.secondary)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .navigationTitle("مكتبتي")
        }
    }
}

// MARK: - الإعدادات وحول

struct SettingsView: View {
    @ObservedObject var store: Store
    @AppStorage("quizCount") private var quizCount = 12
    @AppStorage("soundOn") private var soundOn = true
    @AppStorage("hapticsOn") private var hapticsOn = true
    var body: some View {
        NavigationStack {
            Form {
                Section("الاختبار") {
                    Picker("عدد الأسئلة", selection: $quizCount) {
                        Text("5 أسئلة").tag(5)
                        Text("10 أسئلة").tag(10)
                        Text("كل الأسئلة").tag(12)
                    }
                    Toggle("أصوات الإجابة", isOn: $soundOn)
                    Toggle("اهتزاز الإجابة", isOn: $hapticsOn)
                    Text("أفضل نتيجة: \(store.bestScore)")
                }
                Section("عن التطبيق") {
                    Text("مرجع الوصول: دروس وأمثلة حية واختبارات في مشاكل إمكانية الوصول مع قارئ الشاشة وطريقة إصلاحها.")
                    Text("إعداد سعود العريفي، مختبر إمكانية وصول رقمية.")
                    Link("ملف سعود على لينكدإن",
                         destination: URL(string: "https://www.linkedin.com/in/saud-alarifi-accessibility/")!)
                    Text("النسخة 1.0")
                }
            }
            .navigationTitle("الإعدادات")
        }
    }
}
