// Stories — a postcard about each city and how it eats, given on the first stop there and kept in
// the journal behind the city's sticker.

extension World {
    static func story(_ id: String) -> String { stories[id] ?? "" }

    static let stories: [String: String] = [
        "london": """
        London eats the whole world, thanks to centuries of trade and of people arriving from everywhere, so a single street can hold a curry house, a Turkish grill and a Caribbean bakery side by side. The old favourites hold their own, though. Fish and chips has been wrapped in paper and eaten by the seaside since the 1860s, and afternoon tea, with scones, clotted cream and jam, is still a small ceremony. People argue happily over whether the cream or the jam goes on first. A cold, drizzly afternoon is what sticky toffee pudding is for.
        """,
        "paris": """
        In Paris, eating well is part of ordinary life. The day starts at the boulangerie, where the baker has been up since four, and a croissant should shatter into flakes at the first bite. Crêpes come from street stands and from little Breton cafés in Montparnasse, and the long lunch, with bread, cheese and a glass of something, is defended by everyone. Market days fill whole streets with cheese, peaches and herbs. Ratatouille comes from Provence in the south, and it is summer in a pot.
        """,
        "rome": """
        Roman cooking is proudly simple: a few ingredients, each very good, and no fuss. The city's four great pastas, cacio e pepe, carbonara, amatriciana and gricia, are built from pecorino cheese, black pepper and cured pork cheek, and every Roman knows exactly how each should be made. Supplì, fried rice balls with mozzarella hidden inside, are a street snack. When you pull one apart the cheese stretches like a telephone cord, which is why Romans call them supplì al telefono. Evenings end with a passeggiata, a slow stroll with a gelato.
        """,
        "istanbul": """
        Istanbul sits on two continents, and its food carries Ottoman palace cooking, Anatolian villages, the Balkans and the Middle East. The day starts with simit, a ring of bread crusted in sesame, sold from red carts on every corner, and dunked in small tulip-shaped glasses of black tea. Fishermen grill mackerel by the Galata Bridge, and lentil soup is the comfort food of every lokanta, the workers' restaurants that serve home cooking. Baklava is a craft passed from master to apprentice, with layers of pastry rolled thin enough to read through.
        """,
        "marrakech": """
        At dusk, the great square of Jemaa el-Fnaa fills with food stalls, smoke from the grills, storytellers and music, and it has done so for centuries. Moroccan cooking balances sweet and savoury, with cinnamon, saffron, preserved lemon, olives and dried fruit. A tagine is named after the clay pot with the pointed lid it slowly cooks in. Mint tea, green tea with a fistful of fresh mint and plenty of sugar, is poured from high above the glass to give it a froth. Offering it is how every guest is welcomed.
        """,
        "cairo": """
        Cairo runs on street food, and much of it is vegetarian, made from beans, lentils and rice. Ful, slow-cooked fava beans, has been eaten for breakfast for thousands of years, and ta'ameya is Egypt's falafel, made with fava beans rather than chickpeas, so it is bright green inside. Koshari, a heap of rice, lentils, pasta and chickpeas under tomato sauce and crispy onions, is the city's favourite lunch, served at shops that make nothing else. Karkadé, hibiscus tea, is drunk hot in winter and iced in summer.
        """,
        "mumbai": """
        Mumbai is a city in a hurry, and it eats on the move. Every lunchtime, the dabbawalas carry around two hundred thousand home-cooked lunches across the city in tiffin tins, by bicycle and train, and they almost never mix one up. Vada pav, a spiced potato fritter in a soft roll with chutneys, was invented to feed mill workers and is still the city's favourite snack. Evenings on Juhu and Chowpatty beaches mean pav bhaji sizzling on giant griddles, and kulfi, dense frozen milk sweetened with cardamom and pistachio, to cool down.
        """,
        "bangkok": """
        In Bangkok, some of the best cooking in the city happens on the pavement. Street vendors, each with one dish they have made for decades, line the sois, the side streets, from morning until long after midnight. Thai food balances four flavours in every bite: sour, sweet, salty and spicy. Tables carry little jars of chilli, fish sauce, sugar and vinegar, so everyone can adjust their own. Tom yum is the hot and sour soup of lemongrass, galangal and lime leaf, and mango sticky rice arrives when the mangoes are sweetest, in spring.
        """,
        "tokyo": """
        Tokyo has more restaurants than any other city on earth, and many are tiny, with eight seats at a counter and one dish made to perfection. Ramen shops have queues around the block and buy their tickets from vending machines by the door. Slurping is polite, because it cools the noodles and shows you're enjoying them. Convenience stores sell onigiri, rice triangles wrapped in seaweed, with clever packaging that keeps the seaweed crisp until you open it. Taiyaki, fish-shaped cakes filled with sweet red bean paste, are a favourite street treat.
        """,
        "kyoto": """
        Kyoto was Japan's capital for over a thousand years, and its food is quiet, seasonal and beautiful to look at. Temple cooking is vegetarian, and the city's soft water makes famous tofu, which is simmered gently as yudofu near the temples where it began. Matcha, finely ground green tea from nearby Uji, is whisked to a froth in the tea ceremony, where every movement is practised for years. Dango, small rice dumplings on a skewer, are eaten under the cherry blossom in spring, often in three colours: pink, white and green.
        """,
        "sydney": """
        Sydney eats outdoors whenever it can, and with all that sunshine it usually can. Barbecues in parks and on beaches are a way of life, cafés open at dawn for surfers, and Australian coffee culture is famously fussy. Ask for a flat white. The meat pie, held in one hand at the football with tomato sauce on top, is a national treasure. Australians and New Zealanders still argue over who invented the pavlova, a meringue named after a Russian ballerina. Lamingtons, sponge squares dipped in chocolate and coconut, turn up at every bake sale.
        """,
        "newyork": """
        New York's food is the story of everyone who arrived through its harbour. Jewish bakers from Eastern Europe brought the bagel, boiled before it is baked for its chewy crust, and Italian families brought pizza. The New York slice is thin, wide and folded in half to eat on the go. Corner bodegas, often with a cat on the shelves, sell sandwiches at any hour, and food carts serve the whole world on one block. New York cheesecake is dense, rich and made with cream cheese.
        """,
        "mexicocity": """
        Mexico City may have more street food than anywhere, and much of it is built on corn. Corn has been ground and pressed into tortillas here since the Aztecs built their city on a lake. Tacos al pastor came with Lebanese immigrants, whose spit-roasted shawarma met Mexican chillies and pineapple. Tamales, steamed in corn husks, are sold from bicycles at dawn with a cup of atole to drink, and churros are dunked in thick hot chocolate. Markets heap up dozens of chillies, fresh and dried, each with its own name and heat.
        """,
        "lima": """
        Lima is one of the great food cities of the world, and Peruvians are rightly proud of it. Ceviche, raw fish 'cooked' in lime juice with chilli and red onion, is eaten at lunchtime, when the fish is freshest. The leftover juice, leche de tigre, is drunk as a pick-me-up. Chinese immigrants brought the wok, and lomo saltado, beef stir-fried with tomatoes and served with chips and rice, is their delicious meeting with Peru. Picarones, rings of sweet potato and squash dough, are fried and drizzled with fig syrup.
        """,
        "delhi": """
        Delhi has been the capital of empires for centuries, and each one left something on the table. The Mughals brought rich, slow-cooked curries and breads from the tandoor oven. Butter chicken was created in a Delhi restaurant in the 1950s, to use up tandoori chicken in a buttery tomato sauce. In the narrow lanes of Old Delhi, stalls have fried the same snacks for generations: chole bhature, puffed fried bread with spiced chickpeas, and papdi chaat, crisp wafers with yoghurt, chutney and pomegranate, sweet, sour, crunchy and spicy all at once.
        """,
        "seoul": """
        In Seoul, every meal comes with banchan, little side dishes that keep coming, and the most important is kimchi. Making it is an autumn festival called kimjang, when families gather to salt and spice hundreds of cabbages for the winter. Kimchi jjigae, a bubbling stew of old kimchi, pork and tofu, is pure comfort. At night markets like Gwangjang, aunties fry mung bean pancakes and stir fiery red tteokbokki, chewy rice cakes in chilli paste. Bibimbap is a bowl of rice, vegetables and gochujang, mixed together just before you eat.
        """,
        "atlanta": """
        Soul food grew from the cooking of Black families in the American South, who turned humble ingredients into something glorious and handed it down through generations. Sunday supper means fried chicken, collard greens cooked slowly with smoked meat until they are silky, macaroni and cheese, and cornbread. The juice left in the greens pot is called pot likker and is too good to waste. Hot chicken comes in levels from mild to make-you-cry. Georgia is the Peach State, so peach cobbler, warm with ice cream, ends the meal.
        """,
        "bordeaux": """
        Bordeaux is the wine capital of the world, ringed by thousands of châteaux and vineyards whose names fill wine lists everywhere. The food grew up around the wine: entrecôte steak in a sauce of red wine and shallots, and oysters from the Arcachon basin by the Atlantic, eaten with a squeeze of lemon and a glass of white. Canelés, little caramelised cakes, are said to have been invented by nuns using egg yolks the winemakers didn't need, since they used the whites to clear their wine.
        """,
        "mendoza": """
        Mendoza lies at the foot of the Andes, where melting snow from the mountains flows through old irrigation channels to water the vineyards in a near desert. It makes most of Argentina's wine, above all Malbec. The asado is more than a barbecue: it is a long Sunday gathering around the parrilla grill, run by the asador, who cooks over wood embers for hours, with chimichurri to spoon over the meat. Empanadas are baked in clay ovens, and alfajores, biscuits sandwiched with dulce de leche, go with an afternoon mate.
        """,
    ]
}
