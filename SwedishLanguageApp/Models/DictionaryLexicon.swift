import Foundation

struct DictionaryLexiconEntry: Identifiable {
    let swedish: String
    let english: String
    let partOfSpeech: String
    let gender: String?
    let plural: String?
    let present: String?
    let past: String?
    let supine: String?
    let adjectiveEtt: String?
    let adjectivePlural: String?
    let comparative: String?
    let superlative: String?
    let isCommon: Bool

    var id: String { swedish.lowercased() }

    static let all: [DictionaryLexiconEntry] = {
        let rows = data.split(whereSeparator: \.isNewline)
        return rows.compactMap { row in
            let fields = row.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            guard fields.count >= 3 else { return nil }
            func value(_ index: Int) -> String? {
                guard fields.indices.contains(index) else { return nil }
                let item = fields[index].trimmingCharacters(in: .whitespaces)
                return item.isEmpty ? nil : item
            }
            return DictionaryLexiconEntry(
                swedish: fields[0].trimmingCharacters(in: .whitespaces),
                english: fields[1].trimmingCharacters(in: .whitespaces),
                partOfSpeech: fields[2].trimmingCharacters(in: .whitespaces),
                gender: value(3), plural: value(4),
                present: value(5), past: value(6), supine: value(7),
                adjectiveEtt: value(8), adjectivePlural: value(9),
                comparative: value(10), superlative: value(11),
                isCommon: fields.last?.trimmingCharacters(in: .whitespaces) == "1"
            )
        }
    }()

    static let byWord: [String: DictionaryLexiconEntry] = Dictionary(all.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
    static let commonHeadwords: Set<String> = Set(all.filter(\.isCommon).map(\.id))

    static func entry(for word: String) -> DictionaryLexiconEntry? {
        byWord[word.lowercased()]
    }

    func makeWord() -> SwedishWord {
        SwedishWord(
            text: swedish,
            translation: english,
            phoneticGuide: "",
            audioFileName: "",
            lessonID: "dictionary"
        )
    }

    // Curated A1–A2 everyday vocabulary; grammatical forms are listed only when verified.
    private static let data = """
vara|to be, exist|Verb|||är|var|varit|||||1
ha|to have|Verb|||har|hade|haft|||||1
göra|to do, make|Verb|||gör|gjorde|gjort|||||1
säga|to say|Verb|||säger|sa|sagt|||||
komma|to come|Verb|||kommer|kom|kommit|||||1
gå|to go, walk|Verb|||går|gick|gått|||||1
se|to see|Verb|||ser|såg|sett|||||
ta|to take|Verb|||tar|tog|tagit|||||
få|to get, may|Verb|||får|fick|fått|||||
ge|to give|Verb|||ger|gav|get|||||
veta|to know a fact|Verb|||vet|visste|vetat|||||
kunna|can, be able to|Verb|||kan|kunde|kunnat|||||
vilja|to want|Verb|||vill|ville|velat|||||
behöva|to need|Verb|||behöver|behövde|behövt|||||
tycka|to think, feel|Verb|||tycker|tyckte|tyckt|||||
tänka|to think, plan|Verb|||tänker|tänkte|tänkt|||||
tro|to believe, think|Verb|||tror|trodde|trott|||||
förstå|to understand|Verb|||förstår|förstod|förstått|||||
prata|to talk|Verb|||pratar|pratade|pratat|||||1
tala|to speak|Verb|||talar|talade|talat|||||
fråga|to ask|Verb|||frågar|frågade|frågat|||||
svara|to answer|Verb|||svarar|svarade|svarat|||||
heta|to be called|Verb|||heter|hette|hetat|||||
äta|to eat|Verb|||äter|åt|ätit|||||
dricka|to drink|Verb|||dricker|drack|druckit|||||
sova|to sleep|Verb|||sover|sov|sovit|||||
bo|to live, reside|Verb|||bor|bodde|bott|||||
leva|to live|Verb|||lever|levde|levt|||||
arbeta|to work|Verb|||arbetar|arbetade|arbetat|||||
jobba|to work|Verb|||jobbar|jobbade|jobbat|||||
studera|to study|Verb|||studerar|studerade|studerat|||||
lära|to learn, teach|Verb|||lär|lärde|lärt|||||
läsa|to read|Verb|||läser|läste|läst|||||
skriva|to write|Verb|||skriver|skrev|skrivit|||||
lyssna|to listen|Verb|||lyssnar|lyssnade|lyssnat|||||
höra|to hear|Verb|||hör|hörde|hört|||||
titta|to look, watch|Verb|||tittar|tittade|tittat|||||
spela|to play|Verb|||spelar|spelade|spelat|||||
köpa|to buy|Verb|||köper|köpte|köpt|||||
betala|to pay|Verb|||betalar|betalade|betalat|||||
kosta|to cost|Verb|||kostar|kostade|kostat|||||
öppna|to open|Verb|||öppnar|öppnade|öppnat|||||
stänga|to close|Verb|||stänger|stängde|stängt|||||
börja|to begin|Verb|||börjar|började|börjat|||||
sluta|to stop, finish|Verb|||slutar|slutade|slutat|||||
vänta|to wait|Verb|||väntar|väntade|väntat|||||
hjälpa|to help|Verb|||hjälper|hjälpte|hjälpt|||||
hitta|to find|Verb|||hittar|hittade|hittat|||||
glömma|to forget|Verb|||glömmer|glömde|glömt|||||
minnas|to remember|Verb|||minns|mindes|mints|||||
visa|to show|Verb|||visar|visade|visat|||||
använda|to use|Verb|||använder|använde|använt|||||
laga|to cook, repair|Verb|||lagar|lagade|lagat|||||
städa|to clean|Verb|||städar|städade|städat|||||
tvätta|to wash|Verb|||tvättar|tvättade|tvättat|||||
duscha|to shower|Verb|||duschar|duschade|duschat|||||
vakna|to wake up|Verb|||vaknar|vaknade|vaknat|||||
klä|to dress|Verb|||klär|klädde|klätt|||||
resa|to travel|Verb|||reser|reste|rest|||||
åka|to go, travel by vehicle|Verb|||åker|åkte|åkt|||||
köra|to drive|Verb|||kör|körde|kört|||||
springa|to run|Verb|||springer|sprang|sprungit|||||
simma|to swim|Verb|||simmar|simmade|simmat|||||
träna|to exercise, train|Verb|||tränar|tränade|tränat|||||
promenera|to take a walk|Verb|||promenerar|promenerade|promenerat|||||
regna|to rain|Verb|||regnar|regnade|regnat|||||
snöa|to snow|Verb|||snöar|snöade|snöat|||||
behaga|to please|Verb|||behagar|behagade|behagat|||||
tycka om|to like|Verb|||tycker om|tyckte om|tyckt om|||||1
älska|to love|Verb|||älskar|älskade|älskat|||||
gilla|to like|Verb|||gillar|gillade|gillat|||||
känna|to feel, know someone|Verb|||känner|kände|känt|||||
må|to feel|Verb|||mår|mådde|mått|||||
måste|must, have to|Verb|||måste|måste|måst|||||
ska|will, shall, be going to|Verb|||ska|skulle|skolat|||||
vilja|to want|Verb|||vill|ville|velat|||||
kunna|can, be able to|Verb|||kan|kunde|kunnat|||||
finnas|to exist|Verb|||finns|fanns|funnits|||||
ligga|to lie, be situated|Verb|||ligger|låg|legat|||||
sitta|to sit|Verb|||sitter|satt|suttit|||||
stå|to stand|Verb|||står|stod|stått|||||
lägga|to put, lay|Verb|||lägger|lade|lagt|||||
ställa|to put, place|Verb|||ställer|ställde|ställt|||||
ta på sig|to put on (clothes)|Verb|||tar på sig|tog på sig|tagit på sig|||||
en|a, an (common gender)|Article|en|ena||||||||
ett|a, an (neuter)|Article|ett|etta||||||||1
jag|I|Pronoun|||||||||||1
du|you (singular)|Pronoun|||||||||||1
han|he|Pronoun||||||||||
hon|she|Pronoun||||||||||
vi|we|Pronoun|||||||||||1
ni|you (plural or polite)|Pronoun||||||||||
de|they|Pronoun||||||||||
mig|me|Pronoun||||||||||
dig|you (object)|Pronoun||||||||||
oss|us|Pronoun||||||||||
dem|them|Pronoun||||||||||
min|my, mine (common gender)|Pronoun||||||||||
mitt|my, mine (neuter)|Pronoun||||||||||
mina|my, mine (plural)|Pronoun||||||||||
din|your (common gender)|Pronoun||||||||||
ditt|your (neuter)|Pronoun||||||||||
dina|your (plural)|Pronoun||||||||||
den|it, that (common gender)|Pronoun||||||||||
det|it, that (neuter)|Pronoun||||||||||
vem|who|Pronoun||||||||||
vad|what|Pronoun|||||||||||1
var|where|Adverb||||||||||
när|when|Adverb||||||||||
varför|why|Adverb||||||||||
hur|how|Adverb||||||||||
här|here|Adverb||||||||||
där|there|Adverb||||||||||
nu|now|Adverb|||||||||||1
snart|soon|Adverb||||||||||
alltid|always|Adverb||||||||||
ofta|often|Adverb||||||||||
ibland|sometimes|Adverb||||||||||
aldrig|never|Adverb||||||||||
redan|already|Adverb||||||||||
också|also, too|Adverb||||||||||
bara|only, just|Adverb||||||||||
mycket|much, a lot|Adverb||||||||||
mer|more|Adverb||||||||||
lite|a little|Adverb||||||||||
ganska|quite, fairly|Adverb||||||||||
kanske|maybe|Adverb||||||||||
inte|not|Adverb|||||||||||1
ja|yes|Other|||||||||||1
nej|no|Other|||||||||||1
och|and|Conjunction|||||||||||1
men|but|Conjunction|||||||||||1
eller|or|Conjunction||||||||||
för|for, because|Preposition||||||||||
med|with|Preposition||||||||||
utan|without|Preposition||||||||||
på|on, at|Preposition||||||||||
i|in|Preposition||||||||||
under|under|Preposition||||||||||
över|over|Preposition||||||||||
från|from|Preposition||||||||||
till|to|Preposition|||||||||||1
av|of, by|Preposition||||||||||
hos|at someone's place|Preposition||||||||||
om|about, if|Preposition||||||||||
efter|after|Preposition||||||||||
före|before|Preposition||||||||||
mellan|between|Preposition||||||||||
nära|near|Preposition||||||||||
framför|in front of|Preposition||||||||||
bakom|behind|Preposition||||||||||
mot|toward|Preposition||||||||||
utan|without|Preposition||||||||||
en|one (number)|Numeral||||||||||
två|two|Numeral||||||||||
tre|three|Numeral||||||||||
fyra|four|Numeral||||||||||
fem|five|Numeral||||||||||
sex|six|Numeral||||||||||
sju|seven|Numeral||||||||||
åtta|eight|Numeral||||||||||
nio|nine|Numeral||||||||||
tio|ten|Numeral|||||||||||1
elva|eleven|Numeral||||||||||
tolv|twelve|Numeral||||||||||
tretton|thirteen|Numeral||||||||||
fjorton|fourteen|Numeral||||||||||
femton|fifteen|Numeral||||||||||
sexton|sixteen|Numeral||||||||||
sjutton|seventeen|Numeral||||||||||
arton|eighteen|Numeral||||||||||
nitton|nineteen|Numeral||||||||||
tjugo|twenty|Numeral||||||||||
trettio|thirty|Numeral||||||||||
fyrtio|forty|Numeral||||||||||
femtio|fifty|Numeral||||||||||
hundra|hundred|Numeral||||||||||
tusen|thousand|Numeral||||||||||
dag|day|Noun|en|dagar · dagarna||||||||
natt|night|Noun|en|nätter · nätterna||||||||
morgon|morning|Noun|en|morgnar · morgnarna|||||||1
kväll|evening|Noun|en|kvällar · kvällarna||||||
vecka|week|Noun|en|veckor · veckorna||||||
månad|month|Noun|en|månader · månaderna||||||
år|year|Noun|ett|år · åren||||||
tid|time|Noun|en|tider · tiderna||||||||
gång|time, occasion|Noun|en|gånger · gångerna||||||
person|person|Noun|en|personer · personerna||||||
människa|human being|Noun|en|människor · människorna||||||
man|man|Noun|en|män · männen||||||
kvinna|woman|Noun|en|kvinnor · kvinnorna||||||
barn|child|Noun|ett|barn · barnen||||||
familj|family|Noun|en|familjer · familjerna||||||
vän|friend|Noun|en|vänner · vännerna||||||
namn|name|Noun|ett|namn · namnen||||||
liv|life|Noun|ett|liv · liven||||||
sak|thing|Noun|en|saker · sakerna||||||
plats|place|Noun|en|platser · platserna||||||
hem|home|Noun|ett|hem · hemmen||||||
hus|house|Noun|ett|hus · husen||||||
lägenhet|apartment|Noun|en|lägenheter · lägenheterna||||||
rum|room|Noun|ett|rum · rummen||||||
dörr|door|Noun|en|dörrar · dörrarna||||||
fönster|window|Noun|ett|fönster · fönstren||||||
bord|table|Noun|ett|bord · borden||||||
stol|chair|Noun|en|stolar · stolarna||||||
säng|bed|Noun|en|sängar · sängarna||||||
kök|kitchen|Noun|ett|kök · köken||||||
bad|bathroom, bath|Noun|ett|bad · baden||||||
skola|school|Noun|en|skolor · skolorna||||||
klass|class|Noun|en|klasser · klasserna||||||
lärare|teacher|Noun|en|lärare · lärarna||||||
elev|pupil|Noun|en|elever · eleverna||||||
student|student|Noun|en|studenter · studenterna||||||
språk|language|Noun|ett|språk · språken||||||
ord|word|Noun|ett|ord · orden||||||
fråga|question|Noun|en|frågor · frågorna||||||
svar|answer|Noun|ett|svar · svaren||||||
bok|book|Noun|en|böcker · böckerna||||||
tidning|newspaper, magazine|Noun|en|tidningar · tidningarna||||||
papper|paper|Noun|ett|papper · papperen||||||
arbete|work|Noun|ett|arbeten · arbetena||||||
jobb|job|Noun|ett|jobb · jobben||||||
pengar|money|Noun||pengar||||||
mat|food|Noun|ett||||||
frukost|breakfast|Noun|en|frukostar · frukostarna||||||
lunch|lunch|Noun|en|luncher · luncherna||||||
middag|dinner|Noun|en|middagar · middagarna||||||
kaffe|coffee|Noun|en|kaffen · kaffena||||||
vatten|water|Noun|ett|vatten · vattnen||||||
mjölk|milk|Noun|en||||||
bröd|bread|Noun|ett|bröd · bröden||||||
äpple|apple|Noun|ett|äpplen · äpplena||||||
potatis|potato|Noun|en|potatisar · potatisarna||||||
grönsak|vegetable|Noun|en|grönsaker · grönsakerna||||||
frukt|fruit|Noun|en|frukter · frukterna||||||
fisk|fish|Noun|en|fiskar · fiskarna||||||
kött|meat|Noun|ett|kött · kötten||||||
butik|shop|Noun|en|butiker · butikerna||||||
affär|store, business|Noun|en|affärer · affärerna||||||
peng|coin|Noun|en|pengar · pengarna||||||
bil|car|Noun|en|bilar · bilarna||||||
buss|bus|Noun|en|bussar · bussarna||||||
tåg|train|Noun|ett|tåg · tågen||||||
station|station|Noun|en|stationer · stationerna||||||
biljett|ticket|Noun|en|biljetter · biljetterna||||||
väg|road, way|Noun|en|vägar · vägarna||||||
gata|street|Noun|en|gator · gatorna||||||
stad|city|Noun|en|städer · städerna||||||
land|country|Noun|ett|länder · länderna||||||
vänster|left|Other||||||||||
höger|right|Other||||||||||
dag|day|Noun|en|dagar · dagarna||||||||
väder|weather|Noun|ett|väder · vädren||||||
sol|sun|Noun|en|solar · solarna||||||
regn|rain|Noun|ett|regn · regnen||||||
snö|snow|Noun|en||||||
sommar|summer|Noun|en|somrar · somrarna||||||
vinter|winter|Noun|en|vintrar · vintrarna||||||
vår|spring|Noun|en|vårar · vårarna||||||
höst|autumn|Noun|en|höstar · höstarna||||||
kropp|body|Noun|en|kroppar · kropparna||||||
huvud|head|Noun|ett|huvuden · huvudena||||||
hand|hand|Noun|en|händer · händerna||||||
öga|eye|Noun|ett|ögon · ögonen||||||
fot|foot|Noun|en|fötter · fötterna||||||
hjärta|heart|Noun|ett|hjärtan · hjärtana||||||
hälsa|health|Noun|en|hälsor · hälsorna||||||
problem|problem|Noun|ett|problem · problemen||||||
idé|idea|Noun|en|idéer · idéerna||||||
musik|music|Noun|en|musiker · musikerna||||||
film|film|Noun|en|filmer · filmerna||||||
bild|picture|Noun|en|bilder · bilderna||||||
telefon|phone|Noun|en|telefoner · telefonerna||||||
dator|computer|Noun|en|datorer · datorerna||||||
nyckel|key|Noun|en|nycklar · nycklarna||||||
kläder|clothes|Noun||kläder||||||
skor|shoes|Noun||skor||||||
pengar|money|Noun|en (plural)|pengar||||||
stor|big|Adjective||| | | |stort|stora|större|störst||
liten|small|Adjective||||| |litet|små|mindre|minst||
bra|good|Adjective||||| |bra|bra|bättre|bäst|1
dålig|bad|Adjective||||| |dåligt|dåliga|sämre|sämst||
gammal|old|Adjective||||| |gammalt|gamla|äldre|äldst||
ung|young|Adjective||||| |ungt|unga|yngre|yngst||
tung|heavy|Adjective||||| |tungt|tunga|tyngre|tyngst||
ny|new|Adjective||||| |nytt|nya|nyare|nyast||
vacker|beautiful|Adjective||||| |vackert|vackra|vackrare|vackrast||
lång|long, tall|Adjective||||| |långt|långa|längre|längst||
kort|short|Adjective||||| |kort|korta|kortare|kortast||
varm|warm|Adjective||||| |varmt|varma|varmare|varmast||
kall|cold|Adjective||||| |kallt|kalla|kallare|kallast||
glad|happy|Adjective||||| | glatt|glada|gladare|gladast||
ledsen|sad|Adjective||||| |ledset|ledsna|mer ledsen|mest ledsen||
trött|tired|Adjective||||| |trött|trötta|tröttare|tröttast||
hungrig|hungry|Adjective||||| |hungrigt|hungriga|hungrigare|hungrigast||
törstig|thirsty|Adjective||||| |törstigt|törstiga|törstigare|törstigast||
svår|difficult|Adjective||||| |svårt|svåra|svårare|svårast||
lätt|easy, light|Adjective||||| |lätt|lätta|lättare|lättast||
snabb|fast|Adjective||||| |snabbt|snabba|snabbare|snabbast||
långsam|slow|Adjective||||| |långsamt|långsamma|långsammare|långsammast||
viktig|important|Adjective||||| |viktigt|viktiga|viktigare|viktigast||
rolig|fun, funny|Adjective||||| |roligt|roliga|roligare|roligast||
tråkig|boring|Adjective||||| |tråkigt|tråkiga|tråkigare|tråkigast||
fin|nice, pretty|Adjective||||| |fint|fina|finare|finast||
dyr|expensive|Adjective||||| |dyrt|dyra|dyrare|dyrast||
billig|cheap|Adjective||||| |billigt|billiga|billigare|billigast||
ren|clean|Adjective||||| |rent|rena|renare|renast||
smutsig|dirty|Adjective||||| |smutsigt|smutsiga|smutsigare|smutsigast||
sjuk|ill, sick|Adjective||||| |sjukt|sjuka|sjukare|sjukast||
frisk|healthy|Adjective||||| |friskt|friska|friskare|friskast||
röd|red|Adjective||||| |rött|röda|rödare|rödast||
blå|blue|Adjective||||| |blått|blåa|blåare|blåast||
grön|green|Adjective||||| |grönt|gröna|grönare|grönast||
vit|white|Adjective||||| |vitt|vita|vitare|vitast||
svart|black|Adjective||||| |svart|svarta|svartare|svartast||
gul|yellow|Adjective||||| |gult|gula|gulare|gulast||
mörk|dark|Adjective||||| |mörkt|mörka|mörkare|mörkast||
ljus|light, bright|Adjective||||| |ljust|ljusa|ljusare|ljusast||
nästa|next|Adjective||||| |nästa|nästa|nästa|nästa||
samma|same|Adjective||||| |samma|samma|samma|samma||
"""
}
