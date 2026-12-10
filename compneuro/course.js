/*
 * BME 450/550 Computational Neuroscience, Spring 2027: the one file to edit.
 *
 * Every date, module and assignment on the site comes from this object. The
 * schedule is built from it: each Tuesday and Thursday from firstClass to
 * lastClass becomes a class, an assignment's `launch` date puts "Launch" on
 * that day and its `due` date puts "Report" on that day, `sessions` adds or
 * renames special classes, and `breaks` removes classes. So to move an
 * assignment, change its launch or due date here and every page follows.
 *
 * Each assignment also has a background page, background/a1.html and so on,
 * which explains the model. Its `readings` are listed here, so the background
 * page and the course reading list both draw them from this file. A reading is
 * { authors, year, title, source, url, free, note }: `source` is the journal
 * with volume and pages, or the book and publisher; `url` is a DOI link where
 * there is one; `free` marks one anyone can read without a subscription.
 *
 * Dates are written 'YYYY-MM-DD'. If a date lands on a day with no class, or
 * inside a break, the site shows a yellow warning bar naming it.
 *
 * The site is public: no student names, no rosters, no grades, no email
 * addresses other than the instructor's.
 */
window.COURSE = {
    term: 'Spring 2027',
    status: 'Draft, Spring 2027',

    // Class meetings. Days are 0 = Sunday ... 6 = Saturday.
    meetingDays: [2, 4],
    meetingTime: '3:30 to 4:45 pm',
    room: 'Gorrie Hall 2215',
    // When the IDNE 702 TAs meet to plan each week.
    taMeeting: 'Wednesday, 2:00 to 4:30 pm',
    firstClass: '2027-01-12',
    lastClass: '2027-04-22',

    // No class on any day inside a break.
    breaks: [
        { start: '2027-03-15', end: '2027-03-21', title: 'Spring break', note: 'No class Tuesday Mar 16 or Thursday Mar 18.' },
    ],

    // UAB calendar dates shown on the schedule page.
    keyDates: [
        { date: '2027-01-11', title: 'Classes begin' },
        { date: '2027-01-18', title: 'Martin Luther King Jr. holiday' },
        { date: '2027-01-20', title: 'Last day to add a course' },
        { date: '2027-03-15', end: '2027-03-21', title: 'Spring break' },
        { date: '2027-03-26', title: 'Last day to withdraw with a W' },
        { date: '2027-04-23', title: 'Last day of class' },
        { date: '2027-04-26', end: '2027-04-30', title: 'Final exams' },
    ],

    // Special classes. `title` replaces the class's heading, `note` is added
    // under it, and `noReport: true` says no one reports that day.
    sessions: [
        { date: '2027-01-12', title: 'Kickoff', noReport: true,
          note: 'Charter, choose the overarching question, Cheaha accounts, the class repository, first mentor pairings. No report.' },
        { date: '2027-01-19', title: 'TA-led build session', noReport: true,
          note: 'Cheaha setup, repository practice, debugging. Run by the IDNE 702 TAs. Mark is away.' },
        { date: '2027-01-21', note: 'First report-outs, then a shorter launch.' },
        { date: '2027-01-26', note: 'Normal rhythm from here: launch on Thursday, report on Tuesday.' },
        { date: '2027-04-22', title: 'Last class', note: 'Integration and demo rehearsal.' },
    ],

    // Demo day sits in the final exam week, outside the regular classes.
    demoDay: { start: '2027-04-26', end: '2027-04-30', title: 'Demo day',
               note: 'In the final exam slot, date to be confirmed.' },

    // The overarching question, chosen or rewritten by the class in week 1.
    questions: [
        'How does a noisy, unreliable brain produce reliable behavior?',
        'Why spikes? Why all-or-none pulses rather than continuous signals?',
        'Does the wiring diagram determine the computation?',
        'Is the brain a prediction machine?',
    ],
    // Books and reviews for the whole course, at the top of the reading list.
    // Each assignment's own readings are with the assignment below.
    generalReadings: [
        { authors: 'Gerstner W, Kistler WM, Naud R, Paninski L', year: 2014, title: 'Neuronal Dynamics: From Single Neurons to Networks and Models of Cognition',
          source: 'Cambridge University Press', url: 'https://neuronaldynamics.epfl.ch/online/', free: true,
          note: 'A free online textbook for Module 1 and much of what follows: neuron models, noise and networks, with Python exercises on the same site.' },
        { authors: 'Dayan P, Abbott LF', year: 2001, title: 'Theoretical Neuroscience: Computational and Mathematical Modeling of Neural Systems',
          source: 'MIT Press', url: 'https://www.gatsby.ucl.ac.uk/~dayan/book/',
          note: 'The standard graduate text. Its chapters on neural coding, decoding and reinforcement learning cover Modules 2 and 3.' },
        { authors: 'Sterling P, Laughlin S', year: 2015, title: 'Principles of Neural Design',
          source: 'MIT Press', url: 'https://muse.jhu.edu/book/40220',
          note: 'Why neurons and circuits are built the way they are, argued from energy, noise and information. Good background for the course question.' },
        { authors: 'Faisal AA, Selen LP, Wolpert DM', year: 2008, title: 'Noise in the nervous system',
          source: 'Nature Reviews Neuroscience 9:292-303', url: 'https://doi.org/10.1038/nrn2258', free: true,
          note: 'Where noise comes from at every level, from ion channels to behavior, and how the nervous system copes with it. The course question in one review.' },
    ],

    // Which question (1-based) the draft assignments assume, until the class chooses.
    assumedQuestion: 1,
    thread: 'When is a model of the brain an explanation, and when is it only a prediction?',

    // The five modules, in order, each a layer of the one class system.
    // Every assignment uses the template: question, start (the starting
    // point), minimum (the deliverable that counts as success), stretch, show
    // (what to show on Tuesday). `light: true` marks a lighter assignment and
    // `scheduleNote` adds a line to the schedule on its launch day.
    modules: [
        {
            number: 1,
            title: 'Biophysics of axon and synapse',
            layer: 'The parts',
            summary: 'How a membrane and its channels turn current into spikes, how a synapse turns spikes back into current, and how much of the noise in a neuron is in the parts themselves.',
            assignments: [
                {
                    id: 'A1', launch: '2027-01-14', due: '2027-01-21',
                    scheduleNote: 'First cycle adjusted: due Thursday, not Tuesday.',
                    title: 'An integrate-and-fire neuron and spike-timing reliability',
                    question: 'Does a neuron fire at the same moments every time it gets the same input? Compare constant input with a frozen, fluctuating input, after Mainen and Sejnowski (1995).',
                    start: 'Starter code in Python or MATLAB that makes the two inputs (a constant current and a frozen noisy current) and plots a spike raster, plus the live demo on the home page of this site. The neuron itself is yours to write.',
                    minimum: 'Your own integrate-and-fire neuron, written from scratch, with a raster of 20 repeated trials under constant input and under the same frozen noise on every trial, plus one number for how reliable the timing is.',
                    stretch: 'Map reliability against the noise amplitude and the membrane time constant, or show which features of the input the spikes lock to.',
                    show: 'The two rasters side by side, and your reliability number for each.',
                    readings: [
                        { authors: 'Mainen ZF, Sejnowski TJ', year: 1995, title: 'Reliability of spike timing in neocortical neurons',
                          source: 'Science 268:1503-1506', url: 'https://doi.org/10.1126/science.7770778',
                          note: 'The experiment A1 repeats in a model. Four pages; read it before you build.' },
                        { authors: 'Gerstner W, Kistler WM, Naud R, Paninski L', year: 2014, title: 'Neuronal Dynamics, section 1.3: Integrate-and-fire models',
                          source: 'Cambridge University Press', url: 'https://neuronaldynamics.epfl.ch/online/Ch1.S3.html', free: true,
                          note: 'The leaky integrate-and-fire model derived step by step, in a textbook that is free to read online.' },
                        { authors: 'Schreiber S, Fellous JM, Whitmer D, Tiesinga P, Sejnowski TJ', year: 2003, title: 'A new correlation-based measure of spike timing reliability',
                          source: 'Neurocomputing 52-54:925-931', url: 'https://doi.org/10.1016/S0925-2312(02)00838-X',
                          note: 'Where the reliability number on this page comes from.' },
                        { authors: 'Abbott LF', year: 1999, title: 'Lapicque\u2019s introduction of the integrate-and-fire model neuron (1907)',
                          source: 'Brain Research Bulletin 50:303-304', url: 'https://doi.org/10.1016/S0361-9230(99)00161-6',
                          note: 'Two pages of history: how old the model is, and what Lapicque actually proposed.' },
                    ],
                },
                {
                    id: 'A2', launch: '2027-01-21', due: '2027-01-26',
                    title: 'Hodgkin-Huxley with stochastic channels on Cheaha',
                    question: 'When ion channels open and close at random, how big does a patch of membrane need to be before its spikes become dependable?',
                    start: 'A Hodgkin-Huxley model with a stochastic channel option, set up as a Jupyter or MATLAB session on Cheaha through Open OnDemand.',
                    minimum: 'Voltage traces and spike-time jitter for a small and a large membrane patch under the same input.',
                    stretch: 'Sweep the number of channels and find where jitter stops mattering, or look for spontaneous spikes in the small patch.',
                    show: 'Small patch against large patch, the same input, and the jitter you measured.',
                    readings: [
                        { authors: "Hodgkin AL, Huxley AF", year: 1952, title: "A quantitative description of membrane current and its application to conduction and excitation in nerve",
                          source: "Journal of Physiology 117:500-544", url: "https://doi.org/10.1113/jphysiol.1952.sp004764", free: true,
                          note: "The paper the whole model comes from; read the summary and the sections where the n^4 and m^3h forms are chosen (with their four-particle reading of n^4), since A2 turns those gates into random channels." },
                        { authors: "Schneidman E, Freedman B, Segev I", year: 1998, title: "Ion channel stochasticity may be critical in determining the reliability and precision of spike timing",
                          source: "Neural Computation 10:1679-1703", url: "https://doi.org/10.1162/089976698300017089",
                          note: "A stochastic Hodgkin-Huxley patch that qualitatively reproduces Mainen and Sejnowski's result, and shows that the few channels open near threshold, not the total number, set the reliability and precision of spike timing." },
                        { authors: "Goldwyn JH, Shea-Brown E", year: 2011, title: "The what and where of adding channel noise to the Hodgkin-Huxley equations",
                          source: "PLoS Computational Biology 7:e1002247", url: "https://doi.org/10.1371/journal.pcbi.1002247", free: true,
                          note: "An open-access review of ways to simulate channel noise: the Markov chain model is the standard, some shortcuts (such as subunit noise) give the wrong amount of noise, and their MATLAB code is on ModelDB (138950); use it to check your method and numbers." },
                        { authors: "Gerstner W, Kistler WM, Naud R, Paninski L", year: 2014, title: "Neuronal Dynamics, section 2.2: Hodgkin-Huxley model",
                          source: "Cambridge University Press", url: "https://neuronaldynamics.epfl.ch/online/Ch2.S2.html", free: true,
                          note: "The deterministic Hodgkin-Huxley model explained step by step, free online; note that its Table 2.1 uses values fitted to cortical pyramidal neurons, not the squid values on this page." },
                    ],
                },
                {
                    id: 'A3', launch: '2027-01-28', due: '2027-02-02',
                    title: 'A probabilistic synapse with short-term depression',
                    question: 'A single synapse often fails to release anything. How many synapses does it take to make transmission reliable?',
                    start: 'A model synapse with a release probability and a vesicle pool that runs down with use and recovers.',
                    minimum: 'The response of one synapse to a spike train, then the number of synapses needed to pass a signal reliably.',
                    stretch: 'Show what depression does to a fast versus a slow input rate, and what that could be good for.',
                    show: 'The failure rate against the number of synapses, and what depression changes.',
                    readings: [
                        { authors: "del Castillo J, Katz B", year: 1954, title: "Quantal components of the end-plate potential",
                          source: "Journal of Physiology 124:560-573", url: "https://doi.org/10.1113/jphysiol.1954.sp005129", free: true,
                          note: "The classic paper showing at the frog neuromuscular junction that transmitter is released in random quanta, and that with release lowered some impulses release none at all: the failures A3 counts." },
                        { authors: "Allen C, Stevens CF", year: 1994, title: "An evaluation of causes for unreliability of synaptic transmission",
                          source: "Proceedings of the National Academy of Sciences of the USA 91:10380-10383", url: "https://doi.org/10.1073/pnas.91.22.10380", free: true,
                          note: "Using minimal stimulation in rat hippocampal slices, where more than half of the spikes reaching CA1 synapses evoke nothing, it rules out stimulation, conduction and temperature artifacts and concludes that probabilistic release is the main cause." },
                        { authors: "Tsodyks MV, Markram H", year: 1997, title: "The neural code between neocortical pyramidal neurons depends on neurotransmitter release probability",
                          source: "Proceedings of the National Academy of Sciences of the USA 94:719-723", url: "https://doi.org/10.1073/pnas.94.2.719", free: true,
                          note: "The source of the depression model on this page, tested against paired recordings from neocortical pyramidal neurons, with the argument that release probability decides whether a synapse passes firing rates or synchrony." },
                        { authors: "Abbott LF, Varela JA, Sen K, Nelson SB", year: 1997, title: "Synaptic depression and cortical gain control",
                          source: "Science 275:220-224", url: "https://doi.org/10.1126/science.275.5297.221",
                          note: "For the stretch goal: depression acts as gain control, so equal percentage changes in rate on fast and slow inputs give equal postsynaptic responses." },
                    ],
                },
            ],
        },
        {
            number: 2,
            title: 'Sensory coding (vision and audition)',
            layer: 'The inputs',
            summary: 'How eyes and ears turn the world into spikes, what a good code would look like, and how much of the world a noisy population of neurons can tell you.',
            assignments: [
                {
                    id: 'A4', launch: '2027-02-04', due: '2027-02-09',
                    title: 'A retina-style linear-nonlinear model on natural images',
                    question: 'Why does the retina throw so much of the image away, and could that be the efficient thing to do?',
                    start: 'A set of natural images, open or taken on a phone, and starter code for a center-surround filter followed by a nonlinearity.',
                    minimum: 'A linear-nonlinear model applied to natural images, showing how whitening flattens the image statistics.',
                    stretch: 'Add noise and find the filter that is best for each noise level, as efficient coding predicts.',
                    show: 'An image before and after the model, and the image statistics before and after.',
                    readings: [
                        { authors: "Field DJ", year: 1987, title: "Relations between the statistics of natural images and the response properties of cortical cells",
                          source: "Journal of the Optical Society of America A 4:2379-2394", url: "https://doi.org/10.1364/josaa.4.002379",
                          note: "The measurement A4 repeats: in six natural images the amplitude spectrum falls as about 1/f, the redundancy a retinal filter can remove (most of the paper then turns to cortical codes)." },
                        { authors: "Atick JJ, Redlich AN", year: 1992, title: "What does the retina know about natural scenes?",
                          source: "Neural Computation 4:196-210", url: "https://doi.org/10.1162/neco.1992.4.2.196",
                          note: "The efficient-coding theory behind the stretch goal: the best retinal filter whitens the image spectrum up to the frequency where noise takes over, and becomes a low-pass blur as noise grows." },
                        { authors: "Dan Y, Atick JJ, Reid RC", year: 1996, title: "Efficient coding of natural scenes in the lateral geniculate nucleus: experimental test of a computational theory",
                          source: "Journal of Neuroscience 16:3351-3362", url: "https://doi.org/10.1523/JNEUROSCI.16-10-03351.1996", free: true,
                          note: "The experimental test, in time rather than space: cat LGN responses to natural movies had nearly flat temporal power spectra (3 to 15 Hz), as whitening predicts, and the cells' linear filters largely accounted for it." },
                        { authors: "Pitkow X, Meister M", year: 2012, title: "Decorrelation and efficient coding by retinal ganglion cells",
                          source: "Nature Neuroscience 15:628-635", url: "https://doi.org/10.1038/nn.3064", free: true,
                          note: "The complication: in salamander and macaque retina, ganglion cell spikes are decorrelated mostly by nonlinear processing, chiefly a steep threshold, rather than by the center-surround filter, so read it before you credit your linear stage with everything." },
                    ],
                },
                {
                    id: 'A5', launch: '2027-02-11', due: '2027-02-16',
                    title: 'A cochlear filter bank, phase locking and a Jeffress circuit',
                    question: 'How does the auditory system time sounds finely enough to tell where they come from?',
                    start: 'Recordings of your own voice from a phone or laptop microphone, and starter code for a bank of band-pass filters.',
                    minimum: 'A filter bank run on your own voice, spikes that phase lock to it, and a Jeffress delay-line circuit that recovers the direction of a sound from the time difference between two ears.',
                    stretch: 'Make it work in noise or with two sound sources at once.',
                    show: 'Your voice as the filter bank sees it, and your circuit pointing to the source.',
                    readings: [
                        { authors: "Jeffress LA", year: 1948, title: "A place theory of sound localization",
                          source: "Journal of Comparative and Physiological Psychology 41:35-39", url: "https://doi.org/10.1037/h0061495",
                          note: "The five-page proposal of delay lines and coincidence detectors that A5 builds; read it for the circuit diagram and the idea of a place code for time." },
                        { authors: "Carr CE, Konishi M", year: 1990, title: "A circuit for detection of interaural time differences in the brain stem of the barn owl",
                          source: "Journal of Neuroscience 10:3227-3246", url: "https://doi.org/10.1523/JNEUROSCI.10-10-03227.1990", free: true,
                          note: "The evidence that the barn owl's nucleus laminaris works as a Jeffress circuit; look at how spike arrival time changes with depth (about 160 µs across the nucleus) and how the neurons respond when an imposed ITD cancels that difference." },
                        { authors: "McAlpine D, Jiang D, Palmer AR", year: 2001, title: "A neural code for low-frequency sound localization in mammals",
                          source: "Nature Neuroscience 4:396-401", url: "https://doi.org/10.1038/86049",
                          note: "The challenge to a Jeffress map in mammals: in the guinea pig inferior colliculus, best delays lie outside the head's range and the steepest slopes sit near the midline, which suggests a two-channel code; you need it for the explanation-versus-prediction question." },
                        { authors: "Grothe B, Pecka M", year: 2014, title: "The natural history of sound localization in mammals: a story of neuronal inhibition",
                          source: "Frontiers in Neural Circuits 8:116", url: "https://doi.org/10.3389/fncir.2014.00116", free: true,
                          note: "An open-access review arguing that birds and mammals evolved spatial hearing separately, and why precisely timed inhibition matters in mammalian ITD coding." },
                    ],
                },
                {
                    id: 'A6', launch: '2027-02-18', due: '2027-02-23',
                    title: 'Decoding a stimulus from a noisy population',
                    question: 'Single neurons are noisy. How many does it take to read out a stimulus reliably?',
                    start: 'A population of model neurons with tuning curves and noisy spike counts, and a simple decoder to build on.',
                    minimum: 'A decoder that estimates the stimulus from one trial of population activity, and its error against the number of neurons.',
                    stretch: 'Compare two decoders, or make the noise correlated between neurons and see what changes.',
                    show: 'Decoding error against population size, and where it stops getting better.',
                    readings: [
                        { authors: "Georgopoulos AP, Schwartz AB, Kettner RE", year: 1986, title: "Neuronal population coding of movement direction",
                          source: "Science 233:1416-1419", url: "https://doi.org/10.1126/science.3749885",
                          note: "The original population vector: broadly tuned motor cortex cells, each adding an arrow along its preferred direction weighted by its change in firing, together point where the arm moves, which is the first decoder you will build." },
                        { authors: "Seung HS, Sompolinsky H", year: 1993, title: "Simple models for reading neuronal population codes",
                          source: "Proceedings of the National Academy of Sciences USA 90:10749-10753", url: "https://doi.org/10.1073/pnas.90.22.10749", free: true,
                          note: "Uses maximum likelihood and Fisher information as the benchmark for reading a population and shows the population vector is clearly worse for narrow tuning but close for broad tuning, which is the comparison in the stretch goal." },
                        { authors: "Zohary E, Shadlen MN, Newsome WT", year: 1994, title: "Correlated neuronal discharge rate and its implications for psychophysical performance",
                          source: "Nature 370:140-143", url: "https://doi.org/10.1038/370140a0",
                          note: "Pairs of MT neurons recorded together had weakly correlated spike counts (0.12 on average), and the paper's analysis shows how even that much shared noise limits what pooling more neurons can gain, which is where your error curve may flatten." },
                        { authors: "Kohn A, Coen-Cagli R, Kanitscheider I, Pouget A", year: 2016, title: "Correlations and neuronal population information",
                          source: "Annual Review of Neuroscience 39:237-256", url: "https://doi.org/10.1146/annurev-neuro-070815-013851", free: true,
                          note: "A readable review of the debate since Zohary: which kinds of correlation limit information (differential correlations) and which do not, so read it before making your noise correlated." },
                    ],
                },
            ],
        },
        {
            number: 3,
            title: 'Planning and decision-making',
            layer: 'The core',
            summary: 'How noisy evidence becomes a choice, how two senses are combined, and how a brain learns what to expect.',
            assignments: [
                {
                    id: 'A7', launch: '2027-02-25', due: '2027-03-02',
                    title: 'Your own reaction times and a drift-diffusion model',
                    question: 'Can one simple model explain both how fast and how accurately you decide?',
                    start: 'A short browser reaction-time task to run on yourself, and starter code for a drift-diffusion model.',
                    minimum: 'Your own reaction times and accuracy at two or more levels of difficulty, fitted with a drift-diffusion model.',
                    stretch: 'Change the instructions (speed against accuracy) and see which parameter of the model moves.',
                    show: 'Your reaction-time distributions with the model laid over them.',
                    readings: [
                        { authors: "Ratcliff R", year: 1978, title: "A theory of memory retrieval",
                          source: "Psychological Review 85:59-108", url: "https://doi.org/10.1037/0033-295X.85.2.59",
                          note: "The paper that introduced the diffusion model, as part of a theory of recognition memory, with drift that varies from trial to trial and fits to accuracy, error latencies and whole reaction-time distributions; read it for the model, not the memory theory." },
                        { authors: "Ratcliff R, McKoon G", year: 2008, title: "The diffusion decision model: theory and data for two-choice decision tasks",
                          source: "Neural Computation 20:873-922", url: "https://doi.org/10.1162/neco.2008.12-06-420", free: true,
                          note: "The standard free review: what each parameter means, and experiments in which difficulty moves the drift and speed or accuracy instructions move the bound, as A7 asks you to test on yourself." },
                        { authors: "Wagenmakers EJ, van der Maas HLJ, Grasman RPPP", year: 2007, title: "An EZ-diffusion model for response time and accuracy",
                          source: "Psychonomic Bulletin & Review 14:3-22", url: "https://doi.org/10.3758/bf03194023",
                          note: "Where the EZ formulas on this page come from: three summary numbers per condition give drift, bound and non-decision time with no fitting, a quick first estimate for your own data." },
                        { authors: "Roitman JD, Shadlen MN", year: 2002, title: "Response of neurons in the lateral intraparietal area during a combined visual discrimination reaction time task",
                          source: "Journal of Neuroscience 22:9475-9489", url: "https://doi.org/10.1523/JNEUROSCI.22-21-09475.2002", free: true,
                          note: "LIP neurons that ramp faster for stronger motion and reach a common level before the response, the main evidence that the brain might accumulate evidence to a bound." },
                    ],
                },
                {
                    id: 'A8', launch: '2027-03-04', due: '2027-03-09',
                    title: 'Bayesian combination of vision and hearing',
                    question: 'When your eyes and ears disagree about where something is, do you weigh them the way a Bayesian observer would?',
                    start: 'A browser task that flashes a light and plays a sound at nearby places, and starter code for a Bayesian observer.',
                    minimum: 'Your own localization with vision alone, hearing alone, and both, compared with the Bayesian prediction for the combined case.',
                    stretch: 'Blur the visual target and test whether your weighting shifts toward hearing as the model predicts.',
                    show: 'Prediction against your own data for the combined condition.',
                    readings: [
                        { authors: "Ernst MO, Banks MS", year: 2002, title: "Humans integrate visual and haptic information in a statistically optimal fashion",
                          source: "Nature 415:429-433", url: "https://doi.org/10.1038/415429a",
                          note: "The classic test of reliability-weighted cue combination, and exactly the logic of A8: measure each sense alone, predict the combined weights and precision with nothing left to fit, and compare." },
                        { authors: "Alais D, Burr D", year: 2004, title: "The ventriloquist effect results from near-optimal bimodal integration",
                          source: "Current Biology 14:257-262", url: "https://doi.org/10.1016/j.cub.2004.01.029",
                          note: "The audiovisual localization experiment A8 repeats on yourself. Its blurred visual targets, where sound comes to dominate vision, are the stretch goal." },
                        { authors: "Körding KP, Beierholm U, Ma WJ, Quartz S, Tenenbaum JB, Shams L", year: 2007, title: "Causal inference in multisensory perception",
                          source: "PLoS ONE 2:e943", url: "https://doi.org/10.1371/journal.pone.0000943", free: true,
                          note: "Free to read: the Bayesian observer that first infers whether the light and the sound came from one cause, which shows why the simple weighted average holds only for small conflicts." },
                        { authors: "Rohde M, van Dam LCJ, Ernst M", year: 2016, title: "Statistically optimal multisensory cue integration: a practical tutorial",
                          source: "Multisensory Research 29:279-317", url: "https://doi.org/10.1163/22134808-00002510",
                          note: "A step-by-step guide for newcomers to designing a cue-integration experiment and fitting psychometric functions to test the optimal model." },
                    ],
                },
                {
                    id: 'A9', launch: '2027-03-11', due: '2027-03-23', light: true,
                    scheduleNote: 'Light assignment, due after spring break.',
                    title: 'A temporal-difference learning agent and the dopamine prediction error',
                    question: 'How can a learner predict reward from noisy experience, and what would its error signal look like in the brain?',
                    start: 'A small temporal-difference learning agent in a simple task with a cue and a delayed reward.',
                    minimum: 'The prediction error at the cue and at the reward, before and after learning.',
                    stretch: 'Make the reward unreliable, or leave it out on some trials, and compare the error signal with what dopamine neurons are known to do.',
                    show: 'The prediction error moving from the reward to the cue as the agent learns.',
                    readings: [
                        { authors: "Schultz W, Dayan P, Montague PR", year: 1997, title: "A neural substrate of prediction and reward",
                          source: "Science 275:1593-1599", url: "https://doi.org/10.1126/science.275.5306.1593",
                          note: "The paper that matched dopamine firing to the TD error; its Figure 1 (reward unpredicted, predicted, and predicted but omitted) is what your model should reproduce." },
                        { authors: "Sutton RS, Barto AG", year: 2018, title: "Reinforcement Learning: An Introduction, 2nd edition, chapters 6 and 15",
                          source: "MIT Press", url: "http://incompleteideas.net/book/the-book-2nd.html", free: true,
                          note: "Chapter 6 derives TD learning and chapter 15 sets out the dopamine correspondence and the delay-line (complete serial compound) representation used here, in a textbook the authors put online free." },
                        { authors: "Fiorillo CD, Tobler PN, Schultz W", year: 2003, title: "Discrete coding of reward probability and uncertainty by dopamine neurons",
                          source: "Science 299:1898-1902", url: "https://doi.org/10.1126/science.1077349",
                          note: "The recordings to compare with for the stretch: cue and reward responses scale with reward probability as TD predicts, plus a delay-period ramp, largest at p = 0.5, that the basic model does not produce." },
                        { authors: "Amo R, Matias S, Yamanaka A, Tanaka KF, Uchida N, Watabe-Uchida M", year: 2022, title: "A gradual temporal shift of dopamine responses mirrors the progression of temporal difference error in machine learning",
                          source: "Nature Neuroscience 25:1082-1092", url: "https://doi.org/10.1038/s41593-022-01109-2", free: true,
                          note: "Shows in mice, in dopamine neuron activity and in dopamine release, the gradual backward shift of the response from reward to cue that earlier studies had failed to see, the very thing your heat map shows; free in PMC (PMC9624460)." },
                    ],
                },
            ],
        },
        {
            number: 4,
            title: 'Synthesis of motor responses',
            layer: 'The output',
            summary: 'How a noisy brain still moves a body accurately: noise in movement, decoding intended movement, and closing the loop from a decision to an action.',
            assignments: [
                {
                    id: 'A10', launch: '2027-03-25', due: '2027-03-30',
                    title: 'Your own movement noise with a phone accelerometer',
                    question: 'Does the noise in a movement grow with the force behind it? Test the idea of Harris and Wolpert (1998) on yourself.',
                    start: 'A phone accelerometer app or a small browser page that logs acceleration, and code to read the recordings.',
                    minimum: 'Recordings of your own hand held still, or moving, at several levels of effort, and the variability against force.',
                    stretch: 'Show what signal-dependent noise implies about the best way to move to a target.',
                    show: 'Your noise against force plot, and whether it is a straight line.',
                    readings: [
                        { authors: "Harris CM, Wolpert DM", year: 1998, title: "Signal-dependent noise determines motor planning",
                          source: "Nature 394:780-784", url: "https://doi.org/10.1038/29528",
                          note: "The paper the assignment tests: it assumes only that motor commands carry noise that grows with their size, and shows that choosing the trajectory that minimizes final-position variance predicts smooth saccade and reach profiles and Fitts's speed-accuracy trade-off." },
                        { authors: "Jones KE, Hamilton AF, Wolpert DM", year: 2002, title: "Sources of signal-dependent noise during isometric force production",
                          source: "Journal of Neurophysiology 88:1533-1544", url: "https://doi.org/10.1152/jn.2002.88.3.1533",
                          note: "In the thumb's extensor pollicis longus, force variability rose linearly with mean force in voluntary contractions but stayed constant under electrical stimulation, and a motor-unit pool model showed that orderly recruitment, not a noisy command, makes the line straight." },
                        { authors: "Faisal AA, Selen LP, Wolpert DM", year: 2008, title: "Noise in the nervous system",
                          source: "Nature Reviews Neuroscience 9:292-303", url: "https://doi.org/10.1038/nrn2258", free: true,
                          note: "A free review (PMC2631351) that traces noise from ion channels to behavior and sets motor noise among the other sources, with the principles the nervous system uses to counter it." },
                    ],
                },
                {
                    id: 'A11', launch: '2027-04-01', due: '2027-04-06',
                    title: 'A Kalman-filter reach decoder',
                    question: 'How well can intended movement be read out of a noisy population of motor cortex neurons?',
                    start: 'Simulated motor cortex activity during reaches, or an open reaching dataset from DANDI, and starter code for a linear decoder.',
                    minimum: 'A Kalman filter that decodes hand position or velocity from population activity, compared with a simpler decoder.',
                    stretch: 'Train on one day and test on another, or test with fewer neurons.',
                    show: 'Decoded against true reach paths.',
                    readings: [
                        { authors: "Georgopoulos AP, Kalaska JF, Caminiti R, Massey JT", year: 1982, title: "On the relations between the direction of two-dimensional arm movements and cell discharge in primate motor cortex",
                          source: "Journal of Neuroscience 2:1527-1537", url: "https://doi.org/10.1523/JNEUROSCI.02-11-01527.1982", free: true,
                          note: "The discovery that most direction-tuned motor cortex cells follow a broad cosine of reach direction, the tuning you simulate and the reason one neuron is not enough." },
                        { authors: "Wu W, Gao Y, Bienenstock E, Donoghue JP, Black MJ", year: 2006, title: "Bayesian population decoding of motor cortical activity using a Kalman filter",
                          source: "Neural Computation 18:80-118", url: "https://doi.org/10.1162/089976606774841585",
                          note: "The full paper on Kalman-filter decoding of hand motion from motor cortex (after a 2002 conference version); its linear Gaussian model, least-squares fits and comparison with a linear filter are what A11 builds." },
                        { authors: "Glaser JI, Benjamin AS, Chowdhury RH, Perich MG, Miller LE, Kording KP", year: 2020, title: "Machine learning for neural decoding",
                          source: "eNeuro 7:ENEURO.0506-19.2020", url: "https://doi.org/10.1523/ENEURO.0506-19.2020", free: true,
                          note: "An open-access tutorial on fitting and fairly testing decoders, with Wiener and Kalman filters as baselines on motor cortex data, advice on validation and R2 scoring, and the finding that neural networks beat both." },
                        { authors: "Gilja V, Nuyujukian P, Chestek CA, et al.", year: 2012, title: "A high-performance neural prosthesis enabled by control algorithm design",
                          source: "Nature Neuroscience 15:1752-1757", url: "https://doi.org/10.1038/nn.3265", free: true,
                          note: "A Kalman filter refit to intended velocity during closed-loop cursor control in two monkeys, retrained daily on threshold crossings per electrode; read it for why a decoder fit to arm movements underperforms in closed loop." },
                    ],
                },
                {
                    id: 'A12', launch: '2027-04-08', due: '2027-04-13',
                    title: 'Closing the loop from a decision to a simulated body',
                    question: 'Can a decision model drive a simulated body to act reliably, even with noise at every stage?',
                    start: 'The class’s decision model from Module 3 and a simple simulated arm or body.',
                    minimum: 'A loop in which a decision launches a movement and the outcome is fed back.',
                    stretch: 'Add sensory feedback during the movement so it can correct itself.',
                    show: 'The loop running live, and one case where it fails.',
                    readings: [
                        { authors: "Todorov E, Jordan MI", year: 2002, title: "Optimal feedback control as a theory of motor coordination",
                          source: "Nature Neuroscience 5:1226-1235", url: "https://doi.org/10.1038/nn963",
                          note: "The classic argument that a noisy controller should correct only the errors that threaten the goal, not track one fixed path; read it before you design your stretch-goal controller." },
                        { authors: "Resulaj A, Kiani R, Wolpert DM, Shadlen MN", year: 2009, title: "Changes of mind in decision-making",
                          source: "Nature 461:263-266", url: "https://doi.org/10.1038/nature08275", free: true,
                          note: "A drift-diffusion decision reported by moving a handle, where evidence still in the processing pipeline after the bound is crossed can reverse the hand mid-movement; the most direct model of a decision driving a body." },
                        { authors: "Shadmehr R, Krakauer JW", year: 2008, title: "A computational neuroanatomy for motor control",
                          source: "Experimental Brain Research 185:359-381", url: "https://doi.org/10.1007/s00221-008-1280-5", free: true,
                          note: "A free review of forward models, state estimation, optimal control and error-based learning, the pieces of your loop, and where in the brain each might live." },
                        { authors: "Bogacz R, Brown E, Moehlis J, Holmes P, Cohen JD", year: 2006, title: "The physics of optimal decision making: a formal analysis of models of performance in two-alternative forced-choice tasks",
                          source: "Psychological Review 113:700-765", url: "https://doi.org/10.1037/0033-295X.113.4.700",
                          note: "Shows that the diffusion model has a bound that maximizes reward rate; read the reward-rate sections to set up the time budget your decision and movement now share." },
                    ],
                },
            ],
        },
        {
            number: 5,
            title: 'Systems',
            layer: 'The whole system',
            summary: 'Connect the four layers into one class system, and prepare for demo day.',
            assignments: [
                {
                    id: 'A13', launch: '2027-04-15', due: '2027-04-20',
                    title: 'Connect the class system and prepare for demo day',
                    question: 'Put together, do the parts, inputs, core and output make a system that behaves reliably?',
                    start: 'Everyone’s code and explainers in the class repository.',
                    minimum: 'Your layer connected to its neighbors, with one run of the whole system end to end.',
                    stretch: 'Find where noise is amplified or cancelled as it passes through the system.',
                    show: 'The whole system running, and your part in it.',
                    readings: [
                        { authors: "Osborne LC, Lisberger SG, Bialek W", year: 2005, title: "A sensory source for motor variation",
                          source: "Nature 437:412-416", url: "https://doi.org/10.1038/nature03961", free: true,
                          note: "In monkey smooth pursuit, nearly 92% of the variance in eye trajectory was accounted for by errors in sensing the target's speed, direction and timing plus a small background noise: a noise budget for a whole sensorimotor chain, the kind of question the A13 stretch asks of the class system." },
                        { authors: "Churchland MM, Afshar A, Shenoy KV", year: 2006, title: "A central source of movement variability",
                          source: "Neuron 52:1085-1096", url: "https://doi.org/10.1016/j.neuron.2006.10.034", free: true,
                          note: "The counterpoint: small variations in preparatory activity of monkey cortical neurons predicted variations in the upcoming reach, enough that at least half of reach variability likely arose during preparation, so the core can be a major source of noise." },
                        { authors: "Faisal AA, Selen LP, Wolpert DM", year: 2008, title: "Noise in the nervous system",
                          source: "Nature Reviews Neuroscience 9:292-303", url: "https://doi.org/10.1038/nrn2258", free: true,
                          note: "A readable review of noise from molecules to behavior and of the ways the nervous system averages, filters or corrects it, which covers each layer of the class system in turn." },
                    ],
                },
            ],
        },
    ],

    // Grading weights, in percent. They should add up to 100.
    grading: [
        { component: 'Weekly builds', detail: 'Code, README and tests in the class repository', weight: 40 },
        { component: 'Tuesday report-outs', detail: 'The live demo, the figure and the explanation', weight: 20 },
        { component: 'Learning log', detail: 'A short weekly entry plus a final reflection that shows understanding of every layer, not only the student’s own', weight: 20 },
        { component: 'Demo day and the final class system', detail: 'BME 550 students’ Specific Aims page is graded here', weight: 20 },
    ],
};
