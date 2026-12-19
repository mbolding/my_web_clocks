// World — the places on the trip: the cities with their dishes and their cats, the trains
// and planes between them, and rough outlines of the land, all written out here.

import Foundation

/// How a dish is drawn: its shape, and the colours of its parts. See Kitchen.swift.
enum DishShape: String, Codable {
    case bowl, plate, pastry, cup, skewer, bun, slice, balls, flat, cone, roll, glass, wrap, cake
}

struct RGB: Codable, Hashable {
    var r, g, b: Double
    init(_ r: Double, _ g: Double, _ b: Double) { (self.r, self.g, self.b) = (r, g, b) }
    init(hex: UInt32) {
        r = Double((hex >> 16) & 0xff) / 255
        g = Double((hex >> 8) & 0xff) / 255
        b = Double(hex & 0xff) / 255
    }
}

/// How the cat takes to a dish. Every one is a good time; they're just different.
enum Reaction: String, Codable {
    /// Hearts float up.
    case love
    /// Eyes go wide, sparkles.
    case wow
    /// Whiskers puff at the heat, then a happy face.
    case spicy
    /// Eyes close, a contented little nap.
    case cozy
    /// Licks its paw clean, very pleased.
    case tidy
}

struct Dish: Identifiable, Hashable {
    let id: String
    let name: String
    /// One line on what it is.
    let about: String
    let shape: DishShape
    /// The main food colour, then a second and a third for toppings or fillings.
    let colors: [RGB]
    let reaction: Reaction
    /// How hot it is, from 0 (not at all) to 3 chillies.
    var spice: Int { World.spice[id] ?? 0 }
    /// The name inside a sentence.
    var inWords: String { id == "oysters" ? name : name.lowercased() }
    /// The name with "a" or "an" where it's one thing: "a bagel", but "pad thai".
    var asWish: String {
        let one: Set = ["scone", "croissant", "crepe", "simitbread", "bagel", "pizza", "tamal", "canele", "alfajor", "meatpie", "pavlova", "lamington"]
        return one.contains(id) ? ("aeiou".contains(inWords.prefix(1)) ? "an " : "a ") + inWords : inWords
    }
}

/// The glass that goes with a city's food: its wine where it has one, or its own drink.
struct Pour: Identifiable, Hashable {
    enum Kind: String { case red, white, rose, sparkling, sweet, other }
    let id: String
    let name: String
    let about: String
    let kind: Kind
    let color: RGB
    var isWine: Bool { kind != .other }
}

enum Landmark: String, Codable {
    case clockTower, ironTower, arena, domes, minaret, pyramids, gateway, temple, redTower,
         pagoda, sails, skyline, angel, cathedral, palace, porch, chateau, vineyard
}

/// The cat who lives in a city, to meet and befriend.
struct LocalCat: Hashable {
    let name: String
    let coat: Coat
    /// Where it's found and what it's like, for the journal.
    let note: String
}

struct City: Identifiable, Hashable {
    let id: String
    let name: String
    let country: String
    let lon: Double, lat: Double
    let landmark: Landmark
    let landmarkName: String
    /// The sky behind the postcard, top then bottom.
    let sky: (RGB, RGB)
    let cat: LocalCat
    let dishes: [Dish]
    /// Hello in the local language, said by the city's cat.
    let hello: String

    static func == (a: City, b: City) -> Bool { a.id == b.id }
    func hash(into h: inout Hasher) { h.combine(id) }
}

enum Mode: String, Codable { case train, plane }

struct Link: Hashable {
    let a: String, b: String
    let mode: Mode
    func other(_ id: String) -> String { id == a ? b : a }
    func joins(_ id: String) -> Bool { a == id || b == id }
}

enum World {
    static func d(_ id: String, _ name: String, _ about: String, _ shape: DishShape,
                  _ colors: [UInt32], _ reaction: Reaction) -> Dish {
        Dish(id: id, name: name, about: about, shape: shape, colors: colors.map { RGB(hex: $0) }, reaction: reaction)
    }

    static let cities: [City] = [
        City(id: "london", name: "London", country: "England", lon: -0.13, lat: 51.5,
             landmark: .clockTower, landmarkName: "The clock tower by the river",
             sky: (RGB(hex: 0xA9BCD0), RGB(hex: 0xE7E2D6)),
             cat: LocalCat(name: "Earl Grey", coat: .grey, note: "Naps on a warm bus stop bench and knows every bakery by smell."),
             dishes: [
                d("fishchips", "Fish and chips", "Battered fish and thick chips, with salt and vinegar, wrapped in paper.", .plate, [0xE0A84E, 0xF2D67A, 0x8DB654], .love),
                d("scone", "Scone with jam and cream", "A crumbly scone split open with clotted cream and strawberry jam.", .pastry, [0xE2BB7C, 0xC8323A, 0xFFF6E0], .cozy),
                d("toffee", "Sticky toffee pudding", "A soft date sponge in hot toffee sauce, with a little custard.", .cake, [0x7A4A26, 0xB36B2C, 0xF5D98B], .wow),
             ], hello: "Hello!"),
        City(id: "paris", name: "Paris", country: "France", lon: 2.35, lat: 48.86,
             landmark: .ironTower, landmarkName: "The iron tower",
             sky: (RGB(hex: 0xF5C6B8), RGB(hex: 0xFBEBD8)),
             cat: LocalCat(name: "Brioche", coat: .cream, note: "Sits in a bookshop window on the Left Bank and judges the passers-by."),
             dishes: [
                d("croissant", "Croissant", "Flaky, buttery layers, best still warm in the morning.", .pastry, [0xE5A54B, 0xC9822F, 0xF7DCA0], .love),
                d("crepe", "Crêpe", "A thin pancake folded around melted chocolate, made at a street stall.", .flat, [0xF1CF8C, 0x5B3420, 0xFFFFFF], .wow),
                d("ratatouille", "Ratatouille", "Courgette, aubergine, pepper and tomato, slowly stewed with herbs.", .bowl, [0xC2432F, 0x6E8F3A, 0x7B3F6B], .cozy),
             ], hello: "Bonjour !"),
        City(id: "rome", name: "Rome", country: "Italy", lon: 12.5, lat: 41.9,
             landmark: .arena, landmarkName: "The old arena",
             sky: (RGB(hex: 0xF7D49A), RGB(hex: 0xFCEFD6)),
             cat: LocalCat(name: "Pecorino", coat: .orange, note: "Guards the old ruins and accepts payment in head scratches."),
             dishes: [
                d("cacio", "Cacio e pepe", "Spaghetti with pecorino cheese and lots of black pepper, nothing else.", .bowl, [0xF2DC9B, 0x3B3B3B, 0xFFF3C4], .love),
                d("gelato", "Gelato", "Pistachio and lemon, piled high on a cone.", .cone, [0xB5CF7A, 0xFBF09A, 0xD9A55B], .wow),
                d("suppli", "Supplì", "Fried rice balls with a stringy mozzarella middle.", .balls, [0xC97B32, 0xE8A851, 0xFFF4D6], .tidy),
             ], hello: "Ciao!"),
        City(id: "istanbul", name: "Istanbul", country: "Türkiye", lon: 28.98, lat: 41.01,
             landmark: .domes, landmarkName: "The great domes and minarets",
             sky: (RGB(hex: 0xC6B4E0), RGB(hex: 0xF7E1D2)),
             cat: LocalCat(name: "Simit", coat: .tabby, note: "One of the city's many street cats, fed by everyone on the ferry pier."),
             dishes: [
                d("simitbread", "Simit", "A ring of bread crusted in sesame seeds, sold from red carts.", .bun, [0xB8692E, 0xE9C27A, 0xF3E3B5], .tidy),
                d("baklava", "Baklava", "Thin pastry layered with pistachios and soaked in syrup.", .slice, [0xD9A04A, 0x7DA344, 0xF2C66B], .love),
                d("lentilsoup", "Lentil soup", "Red lentil soup with a squeeze of lemon and chilli butter on top.", .bowl, [0xE08A3C, 0xC73E2A, 0xF7E36D], .cozy),
             ], hello: "Merhaba!"),
        City(id: "marrakech", name: "Marrakech", country: "Morocco", lon: -7.99, lat: 31.63,
             landmark: .minaret, landmarkName: "The tall minaret over the square",
             sky: (RGB(hex: 0xF4A672), RGB(hex: 0xFBE2B6)),
             cat: LocalCat(name: "Saffron", coat: .ginger, note: "Lounges among the spice stalls and smells faintly of cumin."),
             dishes: [
                d("tagine", "Tagine", "Chicken with preserved lemon and olives, cooked under a tall clay lid.", .plate, [0xD99A3E, 0xE9E05A, 0x6B7A2E], .love),
                d("msemen", "Msemen", "A square, flaky flatbread, hot off the griddle with honey.", .flat, [0xE3B35E, 0xC4842C, 0xF6D36B], .tidy),
                d("minttea", "Mint tea", "Green tea with fresh mint and plenty of sugar, poured from up high.", .glass, [0xC9A54A, 0x5E9E4A, 0xF7F2D0], .cozy),
             ], hello: "Salam!"),
        City(id: "cairo", name: "Cairo", country: "Egypt", lon: 31.24, lat: 30.04,
             landmark: .pyramids, landmarkName: "The pyramids at the edge of the city",
             sky: (RGB(hex: 0xF7C779), RGB(hex: 0xFDF0CF)),
             cat: LocalCat(name: "Mau", coat: .spotted, note: "Spotted and quick, with the air of someone whose ancestors were famous."),
             dishes: [
                d("koshari", "Koshari", "Rice, lentils, macaroni and chickpeas under tomato sauce and crispy onions.", .bowl, [0xB54A2C, 0xD9B06A, 0x7A4B2A], .spicy),
                d("taameya", "Ta'ameya", "Egyptian falafel made with fava beans, green with herbs inside.", .balls, [0x8A5A2B, 0x6F9A3E, 0xC48A45], .tidy),
                d("basbousa", "Basbousa", "Semolina cake soaked in syrup, with an almond on every square.", .cake, [0xE0A443, 0xF2D58C, 0xFFF2D8], .love),
             ], hello: "Ahlan!"),
        City(id: "mumbai", name: "Mumbai", country: "India", lon: 72.88, lat: 19.08,
             landmark: .gateway, landmarkName: "The great gateway by the sea",
             sky: (RGB(hex: 0xF7A9A0), RGB(hex: 0xFCE3C6)),
             cat: LocalCat(name: "Chai", coat: .brown, note: "Waits by the tea stall at the station for the evening rush and a saucer of milk."),
             dishes: [
                d("vadapav", "Vada pav", "A spiced potato fritter in a soft bun, with chutneys and a green chilli.", .bun, [0xF0C77E, 0xC98A2E, 0x5FA040], .spicy),
                d("pavbhaji", "Pav bhaji", "A buttery mash of spiced vegetables, scooped up with toasted rolls.", .plate, [0xC9502C, 0xF2D27A, 0x6FA34A], .love),
                d("kulfi", "Kulfi", "Dense frozen milk with cardamom and pistachio, on a stick.", .cone, [0xF5E3B0, 0x9DBB5E, 0xC9B48A], .wow),
             ], hello: "Namaste!"),
        City(id: "bangkok", name: "Bangkok", country: "Thailand", lon: 100.5, lat: 13.75,
             landmark: .temple, landmarkName: "The temple spires by the river",
             sky: (RGB(hex: 0xF9C46B), RGB(hex: 0xFDEDC4)),
             cat: LocalCat(name: "Mali", coat: .siamese, note: "Blue-eyed and chatty, rides the river ferry like she owns it."),
             dishes: [
                d("padthai", "Pad thai", "Stir-fried rice noodles with egg, tofu, peanuts and lime.", .plate, [0xE6B060, 0xD9553A, 0x8DC05A], .love),
                d("mango", "Mango sticky rice", "Sweet ripe mango with coconut sticky rice.", .plate, [0xFFC43D, 0xFFFFFF, 0xF7E6C4], .wow),
                d("tomyum", "Tom yum", "Hot and sour soup with prawns, lemongrass and lime leaves.", .bowl, [0xE0642F, 0xF29B6B, 0x6FA34A], .spicy),
             ], hello: "Sawasdee!"),
        City(id: "tokyo", name: "Tokyo", country: "Japan", lon: 139.69, lat: 35.69,
             landmark: .redTower, landmarkName: "The red and white tower",
             sky: (RGB(hex: 0xB9D3F0), RGB(hex: 0xF4E7EC)),
             cat: LocalCat(name: "Mochi", coat: .white, note: "Lives at a tiny ramen counter and sleeps on the warm noodle boxes."),
             dishes: [
                d("ramen", "Ramen", "Noodles in a rich broth with a soft egg, pork and spring onion.", .bowl, [0xE9C27A, 0xF5D04A, 0x6FA34A], .love),
                d("onigiri", "Onigiri", "A rice triangle wrapped in nori, with salmon inside.", .wrap, [0xFFFFFF, 0x24322A, 0xF08C5A], .tidy),
                d("taiyaki", "Taiyaki", "A fish-shaped cake filled with sweet red bean.", .pastry, [0xD48B3E, 0x6B2E2A, 0xF2C27A], .wow),
             ], hello: "Konnichiwa!"),
        City(id: "kyoto", name: "Kyoto", country: "Japan", lon: 135.77, lat: 35.01,
             landmark: .pagoda, landmarkName: "The five-storey pagoda",
             sky: (RGB(hex: 0xF5BFCF), RGB(hex: 0xFCEFE6)),
             cat: LocalCat(name: "Yuzu", coat: .calico, note: "Naps under the maple trees by a temple gate, and only wakes for snacks."),
             dishes: [
                d("matcha", "Matcha", "Whisked green tea, frothy and bright, with a little sweet on the side.", .cup, [0x7FA843, 0xA9C76A, 0xF1E7D2], .cozy),
                d("yudofu", "Yudofu", "Soft tofu simmered in kelp broth, dipped in a light soy sauce.", .bowl, [0xF8F4EA, 0xD9E6D0, 0x5F7F4A], .cozy),
                d("dango", "Dango", "Three sweet rice dumplings on a stick, glazed and grilled.", .skewer, [0xF5B9C8, 0xFFFFFF, 0x9CC46A], .love),
             ], hello: "Okoshiyasu!"),
        City(id: "sydney", name: "Sydney", country: "Australia", lon: 151.21, lat: -33.87,
             landmark: .sails, landmarkName: "The opera house sails on the harbour",
             sky: (RGB(hex: 0x8FCBEF), RGB(hex: 0xE5F4F7)),
             cat: LocalCat(name: "Lamington", coat: .tortie, note: "Watches the ferries come in from a sunny step on the harbour."),
             dishes: [
                d("meatpie", "Meat pie", "A hand-sized pie of minced beef and gravy, with a dollop of tomato sauce.", .slice, [0xC9893E, 0x6B3A24, 0xC8323A], .love),
                d("pavlova", "Pavlova", "Crisp meringue with whipped cream, passionfruit and berries.", .cake, [0xFFFBF2, 0xF5C23D, 0xD9384A], .wow),
                d("lamington", "Lamington", "Sponge cake dipped in chocolate and rolled in coconut.", .cake, [0x5B3420, 0xFFFFFF, 0xF3E3C4], .tidy),
             ], hello: "G'day!"),
        City(id: "newyork", name: "New York", country: "United States", lon: -74.0, lat: 40.71,
             landmark: .skyline, landmarkName: "The skyline from the harbour",
             sky: (RGB(hex: 0xF3B58A), RGB(hex: 0xF9E5D0)),
             cat: LocalCat(name: "Bodega", coat: .tuxedo, note: "Runs the corner shop, sleeps on the bread shelf, knows all the regulars."),
             dishes: [
                d("bagel", "Bagel", "A chewy bagel with cream cheese and smoked salmon.", .bun, [0xD49A4E, 0xFFFFFF, 0xF08C6A], .love),
                d("pizza", "Pizza slice", "A huge, thin slice you fold in half to eat on the go.", .slice, [0xF2C14E, 0xD9442E, 0xE9B76B], .tidy),
                d("cheesecake", "Cheesecake", "Rich, creamy and tall, on a graham cracker crust.", .cake, [0xFBEBC4, 0xD9A55B, 0xD9384A], .wow),
             ], hello: "Hey there!"),
        City(id: "mexicocity", name: "Mexico City", country: "Mexico", lon: -99.13, lat: 19.43,
             landmark: .angel, landmarkName: "The golden angel on her column",
             sky: (RGB(hex: 0xF7A1B8), RGB(hex: 0xFCE6CF)),
             cat: LocalCat(name: "Churro", coat: .orange, note: "Basks on the warm tiles of a courtyard full of flowers."),
             dishes: [
                d("pastor", "Tacos al pastor", "Marinated pork shaved from a spit, with pineapple, onion and coriander.", .wrap, [0xF4E0B0, 0xC9502C, 0xF5C23D], .spicy),
                d("tamal", "Tamal", "Corn dough steamed in a husk, with a chicken and green salsa filling.", .roll, [0xE8D48A, 0xBFA35A, 0x6FA34A], .cozy),
                d("churros", "Churros", "Fried dough sticks rolled in cinnamon sugar, with hot chocolate.", .skewer, [0xD4913E, 0x5B3420, 0xF2D58C], .love),
             ], hello: "¡Hola!"),
        City(id: "lima", name: "Lima", country: "Peru", lon: -77.04, lat: -12.05,
             landmark: .cathedral, landmarkName: "The cathedral on the main square",
             sky: (RGB(hex: 0xC8D7E0), RGB(hex: 0xF2EBDD)),
             cat: LocalCat(name: "Quinoa", coat: .black, note: "Lives in the park by the sea cliffs, where the city's cats are famous."),
             dishes: [
                d("ceviche", "Ceviche", "Fresh fish cured in lime with red onion, chilli and sweet potato.", .plate, [0xFFF8EC, 0xB5336B, 0xF2A33D], .wow),
                d("lomo", "Lomo saltado", "Beef stir-fried with tomato and onion, served with chips and rice.", .plate, [0x7A3F24, 0xD9442E, 0xF2D27A], .love),
                d("picarones", "Picarones", "Sweet potato and squash doughnuts with a fig syrup.", .balls, [0xC97B32, 0x7A3F24, 0xE6A04E], .cozy),
             ], hello: "¡Hola, amigo!"),
        City(id: "delhi", name: "Delhi", country: "India", lon: 77.21, lat: 28.61,
             landmark: .gateway, landmarkName: "The arch at the end of the long avenue",
             sky: (RGB(hex: 0xF6B27A), RGB(hex: 0xFCE8C8)),
             cat: LocalCat(name: "Jalebi", coat: .ginger, note: "Patrols the spice market in Old Delhi and sneezes at the chilli stalls."),
             dishes: [
                d("chole", "Chole bhature", "Spicy chickpea curry with huge puffed fried breads.", .plate, [0xB5582C, 0xF2D08A, 0x6FA34A], .spicy),
                d("butterchicken", "Butter chicken", "Tandoori chicken in a creamy, gently spiced tomato sauce, with naan.", .bowl, [0xE0702F, 0xF7C98A, 0x6FA34A], .love),
                d("chaat", "Papdi chaat", "Crisp wafers with chickpeas, yoghurt, tamarind and green chutney, chilli on top.", .plate, [0xE8C27A, 0xFFFFFF, 0x6FA34A], .spicy),
             ], hello: "Namaste ji!"),
        City(id: "seoul", name: "Seoul", country: "South Korea", lon: 126.98, lat: 37.57,
             landmark: .palace, landmarkName: "The palace gate under the mountains",
             sky: (RGB(hex: 0xB8D8E8), RGB(hex: 0xF6EBDD)),
             cat: LocalCat(name: "Kimchi", coat: .tabby, note: "Holds court at a night market stall and gets the first fish cake of the evening."),
             dishes: [
                d("tteokbokki", "Tteokbokki", "Chewy rice cakes in a sweet, fiery red chilli sauce, with fish cakes.", .bowl, [0xD9301E, 0xF7E6C8, 0xF29B6B], .spicy),
                d("jjigae", "Kimchi jjigae", "A bubbling stew of kimchi, pork and tofu, served in its own hot pot.", .bowl, [0xC9301E, 0xF8F4EA, 0x6FA34A], .spicy),
                d("bibimbap", "Bibimbap", "Rice with vegetables, beef and an egg, stirred up with chilli paste.", .bowl, [0xF5C23D, 0xD9442E, 0x6FA34A], .love),
             ], hello: "Annyeong!"),
        City(id: "atlanta", name: "Atlanta", country: "United States", lon: -84.39, lat: 33.75,
             landmark: .porch, landmarkName: "A front porch under the peach trees",
             sky: (RGB(hex: 0xF7B48A), RGB(hex: 0xFCEBD2)),
             cat: LocalCat(name: "Peaches", coat: .ginger, note: "Sleeps on a porch swing outside a soul food kitchen and wakes for Sunday supper."),
             dishes: [
                d("hotchicken", "Hot fried chicken", "Crispy fried chicken brushed with cayenne oil, on white bread with pickles.", .plate, [0xB5402A, 0xF2D27A, 0x8DB654], .spicy),
                d("greens", "Collard greens", "Greens slow-cooked with smoked turkey, a splash of vinegar and hot sauce.", .bowl, [0x3F6B2A, 0x6FA34A, 0xC9301E], .cozy),
                d("cobbler", "Peach cobbler", "Warm Georgia peaches under a golden, buttery crust.", .cake, [0xF2A33D, 0xE0B46A, 0xFFF2D8], .love),
             ], hello: "Hey y'all!"),
        City(id: "bordeaux", name: "Bordeaux", country: "France", lon: -0.58, lat: 44.84,
             landmark: .chateau, landmarkName: "A château among the vines",
             sky: (RGB(hex: 0xD9B8D8), RGB(hex: 0xF8EAD8)),
             cat: LocalCat(name: "Merlot", coat: .black, note: "Keeps the mice out of a wine cellar and naps on the oak barrels."),
             dishes: [
                d("canele", "Canelé", "A little fluted cake, caramel-crusted outside and custardy inside.", .cake, [0x7A3A1E, 0xA8572A, 0xF5D98B], .wow),
                d("entrecote", "Entrecôte bordelaise", "Steak in a red wine and shallot sauce, with crispy fries.", .plate, [0x6B2E24, 0xF2D27A, 0x6FA34A], .love),
                d("oysters", "Arcachon oysters", "Oysters from the nearby bay, with lemon and a little shallot vinegar.", .plate, [0xD8D4C8, 0xF0EEE6, 0xF7E36D], .tidy),
             ], hello: "Bonjour, minou !"),
        City(id: "mendoza", name: "Mendoza", country: "Argentina", lon: -68.83, lat: -32.89,
             landmark: .vineyard, landmarkName: "Vineyards under the snowy Andes",
             sky: (RGB(hex: 0x9CC8EC), RGB(hex: 0xF2EEE2)),
             cat: LocalCat(name: "Malbec", coat: .tortie, note: "Walks the vine rows every evening and gets fussed over at the harvest."),
             dishes: [
                d("empanada", "Empanadas", "Baked pastries of beef, onion, egg and olive, with a little chilli heat.", .pastry, [0xD49A4E, 0x7A3F24, 0xF2C66B], .love),
                d("asado", "Asado with chimichurri", "Beef from the grill with a sharp, garlicky herb and chilli sauce.", .plate, [0x7A3F24, 0x4F8A3A, 0xC9301E], .spicy),
                d("alfajor", "Alfajor", "Two soft biscuits round a thick layer of dulce de leche.", .cake, [0xF2DCA8, 0xA8682E, 0xFFFFFF], .cozy),
             ], hello: "¡Hola, che!"),
    ]

    static let links: [Link] = [
        Link(a: "london", b: "paris", mode: .train),
        Link(a: "paris", b: "rome", mode: .train),
        Link(a: "rome", b: "istanbul", mode: .train),
        Link(a: "marrakech", b: "cairo", mode: .train),
        Link(a: "tokyo", b: "kyoto", mode: .train),
        Link(a: "mumbai", b: "delhi", mode: .train),
        Link(a: "paris", b: "bordeaux", mode: .train),
        Link(a: "bordeaux", b: "marrakech", mode: .plane),
        Link(a: "lima", b: "mendoza", mode: .plane),
        Link(a: "newyork", b: "atlanta", mode: .train),
        Link(a: "seoul", b: "tokyo", mode: .plane),
        Link(a: "seoul", b: "bangkok", mode: .plane),
        Link(a: "delhi", b: "bangkok", mode: .plane),
        Link(a: "atlanta", b: "mexicocity", mode: .plane),
        Link(a: "london", b: "newyork", mode: .plane),
        Link(a: "paris", b: "marrakech", mode: .plane),
        Link(a: "rome", b: "cairo", mode: .plane),
        Link(a: "istanbul", b: "mumbai", mode: .plane),
        Link(a: "cairo", b: "mumbai", mode: .plane),
        Link(a: "mumbai", b: "bangkok", mode: .plane),
        Link(a: "bangkok", b: "kyoto", mode: .plane),
        Link(a: "bangkok", b: "sydney", mode: .plane),
        Link(a: "tokyo", b: "sydney", mode: .plane),
        Link(a: "tokyo", b: "newyork", mode: .plane),
        Link(a: "newyork", b: "mexicocity", mode: .plane),
        Link(a: "mexicocity", b: "lima", mode: .plane),
        Link(a: "newyork", b: "lima", mode: .plane),
    ]

    /// How hot each dish is, in chillies. Anything left out has none.
    static let spice: [String: Int] = [
        "koshari": 1, "lentilsoup": 1, "vadapav": 2, "pavbhaji": 2, "padthai": 1, "tomyum": 3,
        "pastor": 2, "tamal": 1, "ceviche": 2, "lomo": 1, "chole": 2, "butterchicken": 1, "chaat": 2,
        "tteokbokki": 3, "jjigae": 2, "bibimbap": 1, "hotchicken": 3, "greens": 1, "empanada": 1, "asado": 1, "tagine": 1, "ramen": 0,
    ]

    /// Each city's glass, by city.
    static let pours: [String: Pour] = [
        "london": Pour(id: "englishfizz", name: "English sparkling wine", about: "Crisp bubbles from the chalky hills of Sussex, like Champagne's cousin.", kind: .sparkling, color: RGB(hex: 0xF3E3A0)),
        "paris": Pour(id: "champagne", name: "Champagne", about: "The famous bubbles from the region east of Paris, for celebrating arrivals.", kind: .sparkling, color: RGB(hex: 0xF5E2A2)),
        "bordeaux": Pour(id: "claret", name: "Bordeaux red", about: "A blend of Merlot and Cabernet, deep and smooth, from the château's own cellar.", kind: .red, color: RGB(hex: 0x6E1A2A)),
        "rome": Pour(id: "frascati", name: "Frascati", about: "A light, golden white from the hills just outside Rome.", kind: .white, color: RGB(hex: 0xF1E08A)),
        "istanbul": Pour(id: "okuzgozu", name: "Öküzgözü", about: "A bright, juicy Anatolian red whose name means \"ox eye\".", kind: .red, color: RGB(hex: 0x8A2234)),
        "marrakech": Pour(id: "gris", name: "Moroccan vin gris", about: "A pale, dry rosé from the vineyards near Meknès.", kind: .rose, color: RGB(hex: 0xF4B9A8)),
        "cairo": Pour(id: "karkade", name: "Karkadé", about: "Chilled hibiscus tea, ruby red and tart, sold on every street.", kind: .other, color: RGB(hex: 0xA3203A)),
        "mumbai": Pour(id: "nashik", name: "Nashik Sauvignon Blanc", about: "Zesty white from India's wine country, a few hours inland.", kind: .white, color: RGB(hex: 0xEDE39A)),
        "delhi": Pour(id: "lassi", name: "Mango lassi", about: "Cold, thick mango yoghurt, the best thing for a mouth on fire.", kind: .other, color: RGB(hex: 0xF7C04A)),
        "bangkok": Pour(id: "thaitea", name: "Thai iced tea", about: "Strong spiced tea over ice with sweet milk, bright orange.", kind: .other, color: RGB(hex: 0xE8853A)),
        "tokyo": Pour(id: "koshu", name: "Koshu", about: "A delicate white wine from the grapes grown below Mount Fuji.", kind: .white, color: RGB(hex: 0xF2EBB8)),
        "kyoto": Pour(id: "sake", name: "Fushimi sake", about: "Soft rice wine brewed with the famous spring water of Fushimi.", kind: .other, color: RGB(hex: 0xF4F4EC)),
        "seoul": Pour(id: "makgeolli", name: "Makgeolli", about: "Milky, gently fizzy rice wine, poured into little bowls.", kind: .other, color: RGB(hex: 0xF2EEE0)),
        "sydney": Pour(id: "shiraz", name: "Barossa Shiraz", about: "A big, peppery red from South Australia's best known valley.", kind: .red, color: RGB(hex: 0x5E1428)),
        "newyork": Pour(id: "riesling", name: "Finger Lakes Riesling", about: "A bright white from the long lakes upstate, apple and lime.", kind: .white, color: RGB(hex: 0xEFE69A)),
        "atlanta": Pour(id: "muscadine", name: "Muscadine wine", about: "Sweet wine from the South's own wild grape, like summer in a glass.", kind: .sweet, color: RGB(hex: 0xC2546A)),
        "mexicocity": Pour(id: "guadalupe", name: "Valle de Guadalupe red", about: "A sunny red from Baja California's wine valley.", kind: .red, color: RGB(hex: 0x7A1E30)),
        "lima": Pour(id: "piscosour", name: "Pisco sour", about: "Grape brandy shaken with lime and egg white, with a drop of bitters on the foam.", kind: .other, color: RGB(hex: 0xF4EFC8)),
        "mendoza": Pour(id: "malbec", name: "Malbec", about: "Inky, plummy red, the pride of the vineyards at the foot of the Andes.", kind: .red, color: RGB(hex: 0x4E1030)),
    ]
    static func pour(_ city: String) -> Pour? { pours[city] }
    static let allPours: [Pour] = cities.compactMap { pours[$0.id] }

    static let byID: [String: City] = Dictionary(uniqueKeysWithValues: cities.map { ($0.id, $0) })
    static func city(_ id: String) -> City { byID[id] ?? cities[0] }
    static let allDishes: [Dish] = cities.flatMap(\.dishes)
    static let dishByID: [String: Dish] = Dictionary(uniqueKeysWithValues: allDishes.map { ($0.id, $0) })
    static func dish(_ id: String) -> Dish { dishByID[id] ?? allDishes[0] }
    /// The city a dish comes from.
    static func home(of dish: String) -> City { cities.first { $0.dishes.contains { $0.id == dish } } ?? cities[0] }

    static func links(from id: String) -> [Link] { links.filter { $0.joins(id) } }
    static func link(_ a: String, _ b: String) -> Link? { links.first { $0.joins(a) && $0.joins(b) } }

    /// Kilometres along the ground between two cities.
    static func distance(_ a: City, _ b: City) -> Double {
        let r = Double.pi / 180
        let h = pow(sin((b.lat - a.lat) * r / 2), 2) + cos(a.lat * r) * cos(b.lat * r) * pow(sin((b.lon - a.lon) * r / 2), 2)
        return 2 * 6371 * asin(min(1, sqrt(h)))
    }

    // MARK: The land

    /// Rough coastlines, as longitude and latitude, smoothed into soft shapes when drawn.
    static let land: [[(Double, Double)]] = [
        // North America
        [(-166, 68), (-156, 71), (-140, 70), (-120, 73), (-95, 72), (-80, 73), (-62, 66), (-56, 52), (-66, 45),
         (-70, 42), (-76, 36), (-81, 31), (-80, 25), (-82, 28), (-90, 30), (-97, 27), (-97, 21), (-94, 18), (-90, 21),
         (-87, 21), (-88, 15), (-83, 10), (-78, 8), (-80, 7), (-86, 11), (-92, 14), (-105, 20), (-110, 24), (-113, 31),
         (-118, 34), (-123, 38), (-124, 43), (-124, 48), (-130, 55), (-140, 60), (-150, 60), (-158, 57), (-165, 61)],
        // Greenland
        [(-54, 60), (-44, 60), (-22, 70), (-19, 80), (-40, 83), (-64, 80), (-70, 77), (-56, 70)],
        // Iceland
        [(-24, 64), (-14, 64), (-14, 66), (-22, 66.5)],
        // South America
        [(-78, 8), (-72, 12), (-62, 11), (-52, 5), (-50, 0), (-35, -6), (-38, -13), (-41, -22), (-48, -26), (-53, -34),
         (-58, -38), (-65, -41), (-66, -46), (-68, -52), (-72, -54), (-75, -48), (-73, -38), (-71, -30), (-70, -18),
         (-76, -14), (-81, -5), (-80, 0), (-77, 4)],
        // Africa
        [(-17, 21), (-16, 28), (-10, 30), (-6, 35.5), (10, 37), (11, 33), (20, 31), (32, 31), (34, 28), (43, 12), (51, 12),
         (51, 10), (40, -3), (40, -10), (35, -20), (33, -26), (28, -33), (20, -35), (18, -30), (12, -17), (13, -6), (9, -1),
         (9, 4), (5, 6), (-4, 5), (-8, 4), (-13, 8), (-17, 14)],
        // Madagascar
        [(44, -25), (47, -25), (50, -15), (49, -12), (44, -17)],
        // Europe and Asia
        [(-9.5, 37), (-9, 43), (-2, 43.5), (-4.5, 48), (2, 51), (8, 54), (10, 57), (5.5, 59), (5, 62), (12, 66), (20, 70),
         (30, 71), (40, 67), (45, 68), (60, 69), (70, 73), (80, 73), (100, 77), (115, 74), (130, 72), (140, 72), (160, 70),
         (170, 70), (180, 68), (178, 64), (165, 60), (162, 56), (156, 51), (155, 58), (142, 59), (140, 53), (135, 45),
         (130, 43), (128, 38), (126, 35), (122, 37), (121, 31), (121, 28), (117, 24), (110, 21), (108, 17), (109, 12),
         (105, 9), (103, 10), (100, 13), (101, 7), (103.5, 1.5), (101, 3), (98, 8), (98, 16), (94, 17), (92, 22), (87, 21),
         (80, 15), (80, 10), (77, 8), (73, 17), (72, 21), (67, 24), (62, 25), (57, 25), (56, 27), (52, 28), (48, 30),
         (50, 26), (56, 24), (59, 22), (55, 17), (44, 12.5), (43, 15), (39, 21), (35, 28), (34, 31), (36, 36), (30, 36),
         (27, 37), (26, 40), (23, 40), (23, 36.5), (21, 38), (19, 41), (14, 45), (12.5, 44), (16, 41.5), (18.5, 40),
         (16, 38), (12, 38.2), (15.5, 40), (11, 42.5), (9, 44.2), (3, 43.2), (3, 42), (-0.5, 38), (-2, 36.7), (-5.5, 36)],
        // Great Britain
        [(-5.5, 50), (1.3, 51), (1.7, 52.7), (-0.3, 54), (-2, 56), (-2, 57.7), (-5, 58.6), (-6, 56.5), (-4.8, 55),
         (-3, 54.5), (-4.5, 53.3), (-4.5, 52), (-3, 51.5)],
        // Ireland
        [(-10, 51.6), (-6, 52), (-6, 55.2), (-8, 55.3), (-10, 54)],
        // Japan
        [(130, 31), (131.5, 33.5), (135, 34), (137, 34.5), (140, 35), (141, 38), (141.5, 40.5), (140.5, 41.3),
         (139.8, 39), (138.5, 37.8), (136.7, 37), (133, 35.5), (130, 33.6)],
        [(140, 42), (145, 43), (145, 44), (142, 45.5), (139.8, 43)],
        // Sri Lanka
        [(79.8, 6), (82, 6.5), (81.5, 9), (80, 9.8)],
        // Sumatra, Java, Borneo, New Guinea
        [(95, 5.5), (98.5, 4), (104, -2), (106, -6), (102, -4.5), (97, 1)],
        [(105, -6), (114, -7), (114.5, -8.6), (106, -7.6)],
        [(109, 2), (111, -3), (116, -4), (119, 1), (117, 7), (114, 4.5)],
        [(131, -1), (141, -2.5), (150, -10), (143, -9), (138, -8), (132, -4)],
        // Australia
        [(114, -22), (115, -34), (118, -35), (124, -33.5), (131, -31.5), (135, -34.5), (138, -35), (140.5, -38),
         (146, -39), (150, -37.5), (153, -31), (153, -25), (146, -19), (142.5, -10.8), (141, -17), (136, -15),
         (137, -12), (131, -11.2), (126, -14), (122, -17.5)],
        // New Zealand
        [(172.7, -34.4), (175, -36.8), (178.5, -37.7), (175, -41.5), (172, -40.7), (174, -39)],
        [(172, -41), (174, -41.5), (171, -44.5), (167, -46.4), (166.5, -45.5), (170, -43)],
    ]

    /// The longitudes and latitudes the map shows, west to east and north to south.
    static let west = -168.0, east = 192.0, north = 78.0, south = -50.0
}
