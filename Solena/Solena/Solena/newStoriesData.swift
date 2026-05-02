import Foundation
import SwiftUI
import Combine

struct Story: Identifiable, Codable, Equatable {
    let id: UUID
    var title: String
    var category: String
    var tags: [String]
    var estimatedMinutes: Int
    var content: String
    var sourceNote: String?
}

final class FavouritesStore: ObservableObject {
    @Published private(set) var favourites: Set<UUID> = []
    private let key = "stories_favourites_ids"

    init() {
        load()
    }

    func isFavourite(id: UUID) -> Bool { favourites.contains(id) }

    func toggle(id: UUID) {
        if favourites.contains(id) { favourites.remove(id) } else { favourites.insert(id) }
        save()
    }

    private func load() {
        if let data = UserDefaults.standard.array(forKey: key) as? [String] {
            let ids = data.compactMap { UUID(uuidString: $0) }
            favourites = Set(ids)
        }
    }

    private func save() {
        let strings = favourites.map { $0.uuidString }
        UserDefaults.standard.set(strings, forKey: key)
    }
}

final class StoriesRepository: ObservableObject {
    @Published private(set) var stories: [Story] = []

    init() {
        loadStories()
    }

    func loadStories() {
        if let url = Bundle.main.url(forResource: "stories", withExtension: "json"),
           let data = try? Data(contentsOf: url),
           let decodedStories = try? JSONDecoder().decode([Story].self, from: data) {
            self.stories = decodedStories
        } else {
            // TODO: If a bundled stories.json exists, load it here.
            // For now, use placeholder stories so the UI is testable.
            self.stories = Self.placeholder
        }
    }

    var categories: [String] {
        let cats = Set(stories.map { $0.category })
        return ["All"] + cats.sorted()
    }

    static let placeholder: [Story] = [
        Story(
            id: UUID(uuidString: "11111111-2222-3333-4444-555555555555")!,
            title: "They Complained About a Rush Order — So We Followed the Contract Exactly",
            category: "Malicious Compliance",
            tags: ["mc_orange_leadtime_001","revenge","malicious compliance","workplace","customer","manufacturing","contract","lead time"],
            estimatedMinutes: 8,
            content: """
I (F33) used to work for a company that manufactured a specific industrial product for several regular clients. These units were quite large, fairly expensive, and had a relatively short service life. Because of that, customers needed to replace them regularly, and over time we became pretty good at predicting when orders would arrive.

Two of our customers were companies I’ll call Lombard and Orange.

Although the products we made for them were similar, they weren’t exactly the same. Switching production between the two meant changing some tooling and adjusting parts of the machining process. There was also a difference in how the products were finished. Orange wanted their units painted bright orange, while Lombard specifically asked that theirs be delivered unpainted. Apparently Lombard had some issue with proprietary paint colours, so they preferred to apply their own coating after delivery.

Lombard was the bigger client. Their orders were usually about twice the size of Orange’s, and since we’d been supplying them for years we had a very good idea of their replacement cycle. Often we would begin preparing parts before the official order even arrived so we could deliver much faster.

At one point Lombard placed an order on behalf of a new subsidiary they were launching. This new division wanted their units painted yellow instead of unpainted. Unfortunately, the first few batches we produced were left unpainted out of habit, assuming they were standard Lombard units.

By the time we realised the mistake the units were already fully assembled. Because of the way the product was designed, we couldn’t paint them after assembly without dismantling everything. Rather than waste them, we stored those units in our warehouse and simply built new yellow ones for the subsidiary. We figured Lombard would probably order more unpainted units eventually anyway.

Then one day Orange contacted us in a bit of a panic.

Apparently they had made a mistake with their paperwork and suddenly needed a batch of replacements urgently. Our official contract listed a lead time of 12 weeks for these products. In practice, because our process was so well established, we could usually get them delivered in around four weeks.

Unfortunately, when Orange contacted us we were already halfway through producing a batch for Lombard. Switching production immediately would have been disruptive.

So we offered Orange two options.

Option one: they could pay a 33% rush premium, and we would change production right away. Realistically this would get the parts to them in about six weeks.

Option two: we could supply some of the unpainted Lombard units we had sitting in storage. They could take those immediately, swap a few add-on components themselves, and paint them if needed.

Orange chose option two.

Everyone seemed happy with the arrangement.

At least at first.

A few weeks later our team was called into a meeting with senior management. We assumed we were going to be congratulated for helping a customer out of a difficult situation.

Instead we were given a serious dressing-down.

It turned out Orange had filed an official complaint stating that the last order they received from us was incorrect and not painted properly. Worse still, these customer satisfaction reports were visible across the industry, meaning potential customers could now see that complaint.

Needless to say, we were furious.

We had the emails showing that Orange had specifically agreed to take those units.

Management reviewed everything and confirmed we hadn’t actually done anything wrong. Yes, technically the parts were not to the usual specification, but Orange had chosen that option themselves as part of the rush arrangement.

That’s when management suggested a new approach.

From that point forward, every Orange order would follow the contract exactly.

No early production.
No favours.
No shortcuts.

If the contract said 12 weeks, then Orange would receive their products in 12 weeks.

Around the same time we also received a message from Lombard praising our team for how easy we were to work with and how smoothly their orders were handled. That was a nice bit of reassurance after everything that had happened.

A few weeks later Orange placed another order.

Normally we would have started preparing parts early like we always did.

This time we waited until the official purchase order arrived.

We built the products quickly — in fact they were finished in about three weeks.

Then we sent them to our warehouse.

And left them there.

Three weeks after placing the order, Orange contacted us asking when the units would be delivered.

We replied that the lead time was 12 weeks.

They responded, “Right, but that’s just the contractual lead time. When can we realistically expect them?”

Our answer was simple.

“Twelve weeks from the order date.”

Week four passed.

Then week five.

By week seven they were contacting us regularly asking if we could speed things up.

Each time we gave the same answer.

“The contractual lead time is twelve weeks.”

By week eight they told us their existing equipment was about to expire and they might have to shut down part of their operation if the replacements didn’t arrive soon.

I’ll admit there was a little bit of satisfaction in replying that production was on schedule for week twelve.

Eventually the delivery truck arrived at their facility.

At 4:56 PM.

On the final day of the twelve-week deadline.

Later we learned that Orange had actually been forced to take a major product line out of service for about three weeks, costing them well into six figures in lost revenue.

They complained again, of course.

But when our management showed them the contract — clearly stating the 12-week lead time — there was nothing they could do.

We had delivered exactly as agreed.

One of their managers later noticed something interesting in the paperwork.

The inspection reports for their units were dated ten weeks earlier.

Which meant they could have had them in week two.

We just smiled and reminded them of the contract.

For the next two years that’s how things worked.

Lombard got their orders as quickly as we could make them.

Orange got theirs in exactly twelve weeks.

Every single time.

⸻

TLDR:
A company asked for a rush order and agreed to take substitute parts. Then they complained publicly that the parts weren’t to specification. After that we followed the contract exactly, delivering their next order at the full 12-week lead time — which forced them to shut down equipment for weeks.
""",
            sourceNote: "Anonymised story written in Reddit style"
        )
    ]
}
