# Painted art for Cat on the Rails

Optional pictures that replace the drawn ones. Save the PNGs with exactly these file names (in `~/Downloads` is fine), then run `Rails/import_art.sh` (it takes a folder, `~/Downloads` by default), which shrinks them into `Rails/Resources/Art/`, scenes as JPEG, and rebuild (`./build.sh rails --install`). Any that are missing stay drawn in code, so they can come a few at a time. If the model can't give a transparent background, ask for plain flat white and they can be cut out.

## Shared style (paste at the start of every prompt)

> Cozy hand-painted storybook illustration, soft gouache texture, warm pastel palette, gentle rounded shapes, thin warm-brown outlines, soft even lighting, no text, no lettering, no logos, no people.

## City scenes (19), `city-<id>.png`, 1600 x 650, opaque

The scene behind the café table: sky, the landmark in the middle distance, and a strip of street along the bottom edge. Make each one in a fresh chat: in one long chat the model copies the last picture's foreground (the London river wall turned up in Paris, Rome, Istanbul and Cairo), so name a foreground that belongs to the city, such as a market stall, a canal edge, a garden path or a tiled pavement. Leave the bottom fifth plain street (the table and cats are drawn over it) and keep the right quarter fairly open (the local cat sits there).

- `city-london.png`: [style] A wide view of London, England: the clock tower by the river in the middle distance under a soft London sky, a quiet street along the bottom. 1600 x 650.
- `city-paris.png`: [style] A wide view of Paris, France: the iron tower in the middle distance under a soft Paris sky, a quiet street along the bottom. 1600 x 650.
- `city-rome.png`: [style] A wide view of Rome, Italy: the old arena in the middle distance under a soft Rome sky, a quiet street along the bottom. 1600 x 650.
- `city-istanbul.png`: [style] A wide view of Istanbul, Türkiye: the great domes and minarets in the middle distance under a soft Istanbul sky, a quiet street along the bottom. 1600 x 650.
- `city-marrakech.png`: [style] A wide view of Marrakech, Morocco: the tall minaret over the square in the middle distance under a soft Marrakech sky, a quiet street along the bottom. 1600 x 650.
- `city-cairo.png`: [style] A wide view of Cairo, Egypt: the pyramids at the edge of the city in the middle distance under a soft Cairo sky, a quiet street along the bottom. 1600 x 650.
- `city-mumbai.png`: [style] A wide view of Mumbai, India: the great gateway by the sea in the middle distance under a soft Mumbai sky, a quiet street along the bottom. 1600 x 650.
- `city-bangkok.png`: [style] A wide view of Bangkok, Thailand: the temple spires by the river in the middle distance under a soft Bangkok sky, a quiet street along the bottom. 1600 x 650.
- `city-tokyo.png`: [style] A wide view of Tokyo, Japan: the red and white tower in the middle distance under a soft Tokyo sky, a quiet street along the bottom. 1600 x 650.
- `city-kyoto.png`: [style] A wide view of Kyoto, Japan: the five-storey pagoda in the middle distance under a soft Kyoto sky, a quiet street along the bottom. 1600 x 650.
- `city-sydney.png`: [style] A wide view of Sydney, Australia: the opera house sails on the harbour in the middle distance under a soft Sydney sky, a quiet street along the bottom. 1600 x 650.
- `city-newyork.png`: [style] A wide view of New York, United States: the skyline from the harbour in the middle distance under a soft New York sky, a quiet street along the bottom. 1600 x 650.
- `city-mexicocity.png`: [style] A wide view of Mexico City, Mexico: the golden angel on her column in the middle distance under a soft Mexico City sky, a quiet street along the bottom. 1600 x 650.
- `city-lima.png`: [style] A wide view of Lima, Peru: the cathedral on the main square in the middle distance under a soft Lima sky, a quiet street along the bottom. 1600 x 650.
- `city-delhi.png`: [style] A wide view of Delhi, India: the arch at the end of the long avenue in the middle distance under a soft Delhi sky, a quiet street along the bottom. 1600 x 650.
- `city-seoul.png`: [style] A wide view of Seoul, South Korea: the palace gate under the mountains in the middle distance under a soft Seoul sky, a quiet street along the bottom. 1600 x 650.
- `city-atlanta.png`: [style] A wide view of Atlanta, United States: a front porch under the peach trees in the middle distance under a soft Atlanta sky, a quiet street along the bottom. 1600 x 650.
- `city-bordeaux.png`: [style] A wide view of Bordeaux, France: a château among the vines in the middle distance under a soft Bordeaux sky, a quiet street along the bottom. 1600 x 650.
- `city-mendoza.png`: [style] A wide view of Mendoza, Argentina: vineyards under the snowy andes in the middle distance under a soft Mendoza sky, a quiet street along the bottom. 1600 x 650.

## Dishes (57), `dish-<id>.png`, 1024 x 768, transparent

One dish seen from a three-quarter angle, on a simple cream plate or bowl, centred, filling about two thirds of the frame.

- `dish-fishchips.png`: [style] Fish and chips: battered fish and thick chips, with salt and vinegar, wrapped in paper. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-scone.png`: [style] Scone with jam and cream: a crumbly scone split open with clotted cream and strawberry jam. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-toffee.png`: [style] Sticky toffee pudding: a soft date sponge in hot toffee sauce, with a little custard. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-croissant.png`: [style] Croissant: flaky, buttery layers, best still warm in the morning. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-crepe.png`: [style] Crêpe: a thin pancake folded around melted chocolate, made at a street stall. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-ratatouille.png`: [style] Ratatouille: courgette, aubergine, pepper and tomato, slowly stewed with herbs. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-cacio.png`: [style] Cacio e pepe: spaghetti with pecorino cheese and lots of black pepper, nothing else. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-gelato.png`: [style] Gelato: pistachio and lemon, piled high on a cone. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-suppli.png`: [style] Supplì: fried rice balls with a stringy mozzarella middle. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-simitbread.png`: [style] Simit: a ring of bread crusted in sesame seeds, sold from red carts. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-baklava.png`: [style] Baklava: thin pastry layered with pistachios and soaked in syrup. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-lentilsoup.png`: [style] Lentil soup: red lentil soup with a squeeze of lemon and chilli butter on top. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-tagine.png`: [style] Tagine: chicken with preserved lemon and olives, cooked under a tall clay lid. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-msemen.png`: [style] Msemen: a square, flaky flatbread, hot off the griddle with honey. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-minttea.png`: [style] Mint tea: green tea with fresh mint and plenty of sugar, poured from up high. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-koshari.png`: [style] Koshari: rice, lentils, macaroni and chickpeas under tomato sauce and crispy onions. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-taameya.png`: [style] Ta'ameya: egyptian falafel made with fava beans, green with herbs inside. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-basbousa.png`: [style] Basbousa: semolina cake soaked in syrup, with an almond on every square. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-vadapav.png`: [style] Vada pav: a spiced potato fritter in a soft bun, with chutneys and a green chilli. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-pavbhaji.png`: [style] Pav bhaji: a buttery mash of spiced vegetables, scooped up with toasted rolls. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-kulfi.png`: [style] Kulfi: dense frozen milk with cardamom and pistachio, on a stick. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-padthai.png`: [style] Pad thai: stir-fried rice noodles with egg, tofu, peanuts and lime. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-mango.png`: [style] Mango sticky rice: sweet ripe mango with coconut sticky rice. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-tomyum.png`: [style] Tom yum: hot and sour soup with prawns, lemongrass and lime leaves. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-ramen.png`: [style] Ramen: noodles in a rich broth with a soft egg, pork and spring onion. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-onigiri.png`: [style] Onigiri: a rice triangle wrapped in nori, with salmon inside. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-taiyaki.png`: [style] Taiyaki: a fish-shaped cake filled with sweet red bean. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-matcha.png`: [style] Matcha: whisked green tea, frothy and bright, with a little sweet on the side. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-yudofu.png`: [style] Yudofu: soft tofu simmered in kelp broth, dipped in a light soy sauce. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-dango.png`: [style] Dango: three sweet rice dumplings on a stick, glazed and grilled. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-meatpie.png`: [style] Meat pie: a hand-sized pie of minced beef and gravy, with a dollop of tomato sauce. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-pavlova.png`: [style] Pavlova: crisp meringue with whipped cream, passionfruit and berries. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-lamington.png`: [style] Lamington: sponge cake dipped in chocolate and rolled in coconut. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-bagel.png`: [style] Bagel: a chewy bagel with cream cheese and smoked salmon. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-pizza.png`: [style] Pizza slice: a huge, thin slice you fold in half to eat on the go. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-cheesecake.png`: [style] Cheesecake: rich, creamy and tall, on a graham cracker crust. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-pastor.png`: [style] Tacos al pastor: marinated pork shaved from a spit, with pineapple, onion and coriander. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-tamal.png`: [style] Tamal: corn dough steamed in a husk, with a chicken and green salsa filling. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-churros.png`: [style] Churros: fried dough sticks rolled in cinnamon sugar, with hot chocolate. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-ceviche.png`: [style] Ceviche: fresh fish cured in lime with red onion, chilli and sweet potato. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-lomo.png`: [style] Lomo saltado: beef stir-fried with tomato and onion, served with chips and rice. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-picarones.png`: [style] Picarones: sweet potato and squash doughnuts with a fig syrup. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-chole.png`: [style] Chole bhature: spicy chickpea curry with huge puffed fried breads. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-butterchicken.png`: [style] Butter chicken: tandoori chicken in a creamy, gently spiced tomato sauce, with naan. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-chaat.png`: [style] Papdi chaat: crisp wafers with chickpeas, yoghurt, tamarind and green chutney, chilli on top. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-tteokbokki.png`: [style] Tteokbokki: chewy rice cakes in a sweet, fiery red chilli sauce, with fish cakes. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-jjigae.png`: [style] Kimchi jjigae: a bubbling stew of kimchi, pork and tofu, served in its own hot pot. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-bibimbap.png`: [style] Bibimbap: rice with vegetables, beef and an egg, stirred up with chilli paste. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-hotchicken.png`: [style] Hot fried chicken: crispy fried chicken brushed with cayenne oil, on white bread with pickles. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-greens.png`: [style] Collard greens: greens slow-cooked with smoked turkey, a splash of vinegar and hot sauce. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-cobbler.png`: [style] Peach cobbler: warm Georgia peaches under a golden, buttery crust. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-canele.png`: [style] Canelé: a little fluted cake, caramel-crusted outside and custardy inside. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-entrecote.png`: [style] Entrecôte bordelaise: steak in a red wine and shallot sauce, with crispy fries. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-oysters.png`: [style] Arcachon oysters: oysters from the nearby bay, with lemon and a little shallot vinegar. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-empanada.png`: [style] Empanadas: baked pastries of beef, onion, egg and olive, with a little chilli heat. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-asado.png`: [style] Asado with chimichurri: beef from the grill with a sharp, garlicky herb and chilli sauce. On a plain cream plate, three-quarter view, isolated on a transparent background.
- `dish-alfajor.png`: [style] Alfajor: two soft biscuits round a thick layer of dulce de leche. On a plain cream plate, three-quarter view, isolated on a transparent background.

## Glasses (19), `glass-<id>.png`, 512 x 576, transparent

One glass or cup, upright, centred, nothing else.

- `glass-englishfizz.png`: [style] A glass of English sparkling wine: crisp bubbles from the chalky hills of Sussex, like Champagne's cousin. Upright, centred, isolated on a transparent background.
- `glass-champagne.png`: [style] A glass of Champagne: the famous bubbles from the region east of Paris, for celebrating arrivals. Upright, centred, isolated on a transparent background.
- `glass-claret.png`: [style] A glass of Bordeaux red: a blend of Merlot and Cabernet, deep and smooth, from the château's own cellar. Upright, centred, isolated on a transparent background.
- `glass-frascati.png`: [style] A glass of Frascati: a light, golden white from the hills just outside Rome. Upright, centred, isolated on a transparent background.
- `glass-okuzgozu.png`: [style] A glass of Öküzgözü: a bright, juicy Anatolian red whose name means "ox eye". Upright, centred, isolated on a transparent background.
- `glass-gris.png`: [style] A glass of Moroccan vin gris: a pale, dry rosé from the vineyards near Meknès. Upright, centred, isolated on a transparent background.
- `glass-karkade.png`: [style] A glass of Karkadé: chilled hibiscus tea, ruby red and tart, sold on every street. Upright, centred, isolated on a transparent background.
- `glass-nashik.png`: [style] A glass of Nashik Sauvignon Blanc: zesty white from India's wine country, a few hours inland. Upright, centred, isolated on a transparent background.
- `glass-lassi.png`: [style] A glass of Mango lassi: cold, thick mango yoghurt, the best thing for a mouth on fire. Upright, centred, isolated on a transparent background.
- `glass-thaitea.png`: [style] A glass of Thai iced tea: strong spiced tea over ice with sweet milk, bright orange. Upright, centred, isolated on a transparent background.
- `glass-koshu.png`: [style] A glass of Koshu: a delicate white wine from the grapes grown below Mount Fuji. Upright, centred, isolated on a transparent background.
- `glass-sake.png`: [style] A glass of Fushimi sake: soft rice wine brewed with the famous spring water of Fushimi. Upright, centred, isolated on a transparent background.
- `glass-makgeolli.png`: [style] A glass of Makgeolli: milky, gently fizzy rice wine, poured into little bowls. Upright, centred, isolated on a transparent background.
- `glass-shiraz.png`: [style] A glass of Barossa Shiraz: a big, peppery red from South Australia's best known valley. Upright, centred, isolated on a transparent background.
- `glass-riesling.png`: [style] A glass of Finger Lakes Riesling: a bright white from the long lakes upstate, apple and lime. Upright, centred, isolated on a transparent background.
- `glass-muscadine.png`: [style] A glass of Muscadine wine: sweet wine from the South's own wild grape, like summer in a glass. Upright, centred, isolated on a transparent background.
- `glass-guadalupe.png`: [style] A glass of Valle de Guadalupe red: a sunny red from Baja California's wine valley. Upright, centred, isolated on a transparent background.
- `glass-piscosour.png`: [style] A glass of Pisco sour: grape brandy shaken with lime and egg white, with a drop of bitters on the foam. Upright, centred, isolated on a transparent background.
- `glass-malbec.png`: [style] A glass of Malbec: inky, plummy red, the pride of the vineyards at the foot of the Andes. Upright, centred, isolated on a transparent background.

## Journal stickers (19), `sticker-<city id>.png`, 512 x 512 each, transparent
Four to a sheet, a 2 by 2 grid on plain flat white, as `sticker-sheet-NN.png` (square). Each is a die-cut travel sticker of the city's landmark: a small rounded vignette with a thick white border all round and a faint drop shadow, like a sticker peeled for a scrapbook. No words on them.
> [style] A sheet of four die-cut travel stickers in a 2 by 2 grid on a plain flat white background, each a small rounded vignette with a thick white sticker border and a faint shadow, evenly spaced with clear white space between them: top left, LANDMARK1; top right, LANDMARK2; bottom left, LANDMARK3; bottom right, LANDMARK4. Square.
Sheets for the manifest:

### sticker-sheet-01.png
- top left: `sticker-london.png`, the clock tower by the river in London
- top right: `sticker-paris.png`, the iron tower in Paris
- bottom left: `sticker-rome.png`, the old arena in Rome
- bottom right: `sticker-istanbul.png`, the great domes and minarets in Istanbul

### sticker-sheet-02.png
- top left: `sticker-marrakech.png`, the tall minaret over the square in Marrakech
- top right: `sticker-cairo.png`, the pyramids at the edge of the city in Cairo
- bottom left: `sticker-mumbai.png`, the great gateway by the sea in Mumbai
- bottom right: `sticker-bangkok.png`, the temple spires by the river in Bangkok

### sticker-sheet-03.png
- top left: `sticker-tokyo.png`, the red and white tower in Tokyo
- top right: `sticker-kyoto.png`, the five-storey pagoda in Kyoto
- bottom left: `sticker-sydney.png`, the opera house sails on the harbour in Sydney
- bottom right: `sticker-newyork.png`, the skyline from the harbour in New York

### sticker-sheet-04.png
- top left: `sticker-mexicocity.png`, the golden angel on her column in Mexico City
- top right: `sticker-lima.png`, the cathedral on the main square in Lima
- bottom left: `sticker-delhi.png`, the arch at the end of the long avenue in Delhi
- bottom right: `sticker-seoul.png`, the palace gate under the mountains in Seoul

### sticker-sheet-05.png
- top left: `sticker-atlanta.png`, a front porch under the peach trees in Atlanta
- top right: `sticker-bordeaux.png`, a château among the vines in Bordeaux
- bottom left: `sticker-mendoza.png`, vineyards under the snowy Andes in Mendoza

## Local cats (19), `cat-<city id>.png`, 512 x 512 each, transparent
Portraits for the journal's cat friends page and for meeting each cat. Four to a sheet, 2 by 2 on plain flat white, as `cat-sheet-NN.png` (square). Each cat sits in a little scene of its own (a small rounded patch of ground with one or two props), friendly, round-faced, sitting or lounging, looking at the viewer. No people.
> [style] A sheet of four cat portraits in a 2 by 2 grid on a plain flat white background, each cat on its own small rounded patch of scene with clear white space between them, friendly round-faced cats looking at the viewer: top left, CAT1; top right, CAT2; bottom left, CAT3; bottom right, CAT4. Square.
Sheets for the manifest:

### cat-sheet-01.png
- top left: `cat-london.png`, Earl Grey, a grey cat in London. Naps on a warm bus stop bench and knows every bakery by smell.
- top right: `cat-paris.png`, Brioche, a cream cat in Paris. Sits in a bookshop window on the Left Bank and judges the passers-by.
- bottom left: `cat-rome.png`, Pecorino, a orange cat in Rome. Guards the old ruins and accepts payment in head scratches.
- bottom right: `cat-istanbul.png`, Simit, a brown tabby cat in Istanbul. One of the city's many street cats, fed by everyone on the ferry pier.

### cat-sheet-02.png
- top left: `cat-marrakech.png`, Saffron, a ginger cat in Marrakech. Lounges among the spice stalls and smells faintly of cumin.
- top right: `cat-cairo.png`, Mau, a spotted silver cat in Cairo. Spotted and quick, with the air of someone whose ancestors were famous.
- bottom left: `cat-mumbai.png`, Chai, a chocolate brown cat in Mumbai. Waits by the tea stall at the station for the evening rush and a saucer of milk.
- bottom right: `cat-bangkok.png`, Mali, a Siamese, with blue eyes cat in Bangkok. Blue-eyed and chatty, rides the river ferry like she owns it.

### cat-sheet-03.png
- top left: `cat-tokyo.png`, Mochi, a white cat in Tokyo. Lives at a tiny ramen counter and sleeps on the warm noodle boxes.
- top right: `cat-kyoto.png`, Yuzu, a calico cat in Kyoto. Naps under the maple trees by a temple gate, and only wakes for snacks.
- bottom left: `cat-sydney.png`, Lamington, a tortoiseshell cat in Sydney. Watches the ferries come in from a sunny step on the harbour.
- bottom right: `cat-newyork.png`, Bodega, a black and white tuxedo cat in New York. Runs the corner shop, sleeps on the bread shelf, knows all the regulars.

### cat-sheet-04.png
- top left: `cat-mexicocity.png`, Churro, a orange cat in Mexico City. Basks on the warm tiles of a courtyard full of flowers.
- top right: `cat-lima.png`, Quinoa, a black cat in Lima. Lives in the park by the sea cliffs, where the city's cats are famous.
- bottom left: `cat-delhi.png`, Jalebi, a ginger cat in Delhi. Patrols the spice market in Old Delhi and sneezes at the chilli stalls.
- bottom right: `cat-seoul.png`, Kimchi, a brown tabby cat in Seoul. Holds court at a night market stall and gets the first fish cake of the evening.

### cat-sheet-05.png
- top left: `cat-atlanta.png`, Peaches, a ginger cat in Atlanta. Sleeps on a porch swing outside a soul food kitchen and wakes for Sunday supper.
- top right: `cat-bordeaux.png`, Merlot, a black cat in Bordeaux. Keeps the mice out of a wine cellar and naps on the oak barrels.
- bottom left: `cat-mendoza.png`, Malbec, a tortoiseshell cat in Mendoza. Walks the vine rows every evening and gets fussed over at the harvest.

## World map, `map-world.png`, 2000 x 1280, opaque

The map is painted over the game's own land shapes, so the cities, drawn by latitude and longitude, land where they belong. Run `python3 tools/map_reference.py ref map-reference.png` for a flat picture of those shapes on the sea, the whole 1000 x 640 stage at twice the size, and give it to the model with:

> Create an image: repaint this world map as a cozy hand-painted storybook illustration, soft gouache texture, warm pastel palette, gentle rounded shapes, thin warm-brown outlines, soft even lighting. Keep the exact same framing, wide aspect ratio and composition: every continent and island must stay in exactly the same position, size and outline as in the attached picture (trace its coastlines; small natural wobbles are fine, but do not move, reshape, add or remove any land). Paint the land in soft cream and pale sage with gentle painted texture, a few tiny hand-painted hills, forests and snowy caps in the far north, and a warm-brown coastline. Paint the sea a calm soft aqua blue, slightly deeper toward the bottom, with a few tiny painted wave marks and a pale shallow band hugging the coasts. No text, no lettering, no labels, no borders, no grid lines, no compass rose, no frame, no decorations, no people, no animals, no cities.

Check it against `python3 tools/map_reference.py mask map-mask.png` (land white on black) before using it: the coasts should sit within a few pixels of the mask. Resize it to 2000 x 1280 if it comes back another size.

## Vehicles, `vehicle-train.png` and `vehicle-plane.png`, transparent

The little train and the plane that carry the cat across the map. They are drawn small (about 50 and 44 points long), so keep them simple, chunky and readable.

- `vehicle-train.png`: [style] A tiny cheerful steam train seen from the side, facing right: a small rounded red engine with a cream trim, a little chimney and a round front, pulling one short cream carriage with two windows, chunky dark wheels. Simple toy-like shapes, isolated on plain flat white. Wide.
- `vehicle-plane.png`: [style] A tiny cheerful passenger plane seen straight from above, nose pointing right, white body with soft blue wings and tail, a round friendly shape, isolated on plain flat white. Square.

## Travel window, `view-countryside.png` and `view-clouds.png`, wide, opaque

The view beside the cat in the corner window while travelling. It slides sideways, repeated with every other copy mirrored, so the edges needn't match exactly. Make each in a fresh chat.

- `view-countryside.png`: [style] A long panoramic strip of gentle countryside as seen sideways from a train window: soft rolling green hills in two or three layers, patchwork fields, a few round trees and hedgerows, a distant red-roofed farmhouse, a little stone bridge over a stream, sheep as tiny white dots, a pale warm sky with soft clouds in the top third. Flat side-on view with the horizon a little above the middle. No foreground fence, no train, no window frame, no rails, no road signs. The left and right edges should match in colour and height so it can repeat seamlessly. Wide 16:9.
- `view-clouds.png`: [style] The view above the clouds from an airplane window, seen straight out sideways: a soft blue sky that fades warmer and paler toward the horizon, a gentle sea of fluffy rounded white clouds filling the bottom third, a few small puffy clouds floating higher up, a hint of warm afternoon sunlight on the cloud tops. No wing, no plane, no window frame, no birds, no sun disc. The left and right edges should match in colour and cloud height so it can repeat seamlessly. Wide 16:9.
