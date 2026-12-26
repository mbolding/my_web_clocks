/*
 * IDNE 702 Computational Neuroscience, Spring 2027: the one file to edit.
 *
 * Every date, module and assignment on the site comes from this object. The
 * schedule is built from it: each Wednesday (meetingDays) from firstClass
 * to lastClass becomes a class, an assignment's `launch` date puts "Launch" on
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
 * Mark exactly one reading in each assignment `required: true`, the one
 * to read first, and one `grad: true`. With `gradForAll: true` below, everyone
 * reads both, and the second is shown as "Also required". The rest are listed as
 * optional, under "Going further".
 *
 * An assignment can also list its materials, which the brief shows as links:
 * `starter` is { files, zip, note }: `files` are the starter code (Python and
 * MATLAB) and any sample data under starter/a1/ and so on, and `zip` is one
 * zip of the MATLAB files and any sample data in a folder a1, made by
 * tools/make_matlab_zips.py (rerun it when a starter .m or data file changes);
 * `task` is { label, href }, a
 * browser task under tasks/ that students run on themselves; `data` is
 * { label, href, note }, an open dataset. `challenges` is a list of
 * { title, text }: optional, ungraded extensions beyond the stretch goal.
 *
 * Dates are written 'YYYY-MM-DD'. If a date lands on a day with no class, or
 * inside a break, the site shows a yellow warning bar naming it. An
 * assignment's `due` can also be 'demo', which means it is reported at demo
 * day (demoDay below) rather than at a class.
 *
 * The site is public: no student names, no rosters, no grades, and no
 * contact details other than the instructor's email address, texting number and
 * web site (markbolding.com, where office hours are scheduled).
 */
window.COURSE = {
    term: 'Spring 2027',
    status: 'Draft, Spring 2027',

    // Class meetings. Days are 0 = Sunday ... 6 = Saturday.
    meetingDays: [3],
    meetingTime: '2:00 to 4:30 pm',
    room: 'GH 3209',
    firstClass: '2027-01-13',
    lastClass: '2027-04-21',
    // The review paper every student writes: when the topic, the outline and
    // the finished paper are due. All three are class days. Keep them in step
    // with the notes on those days under sessions below.
    reviewPaper: { topic: '2027-02-10', outline: '2027-02-24', due: '2027-03-24' },

    // The weekly paper critique: at every class with a report-out from this
    // date on, one student leads a critique of the grad: true reading
    // of the assignment reported that day. The schedule names the paper.
    critiquesFrom: '2027-01-27',
    // Every student reads the reading marked grad: true as well as the required one.
    gradForAll: true,

    // No class on any day inside a break.
    breaks: [
        { start: '2027-03-15', end: '2027-03-21', title: 'Spring break', note: 'No class Wednesday Mar 17.' },
    ],

    // UAB calendar dates shown with the schedule on the Schedule and modules page.
    keyDates: [
        { date: '2027-01-11', title: 'Classes begin' },
        { date: '2027-01-18', title: 'Martin Luther King Jr. holiday' },
        { date: '2027-01-20', title: 'Last day to add a course' },
        { date: '2027-03-15', end: '2027-03-21', title: 'Spring break' },
        { date: '2027-03-26', title: 'Last day to withdraw with a W' },
        { date: '2027-04-23', title: 'Last day of class' },
        { date: '2027-04-26', end: '2027-04-30', title: 'Final exams' },
    ],

    // The checklist on the Start here page, in order. `on` is one or more class
    // days, `by` a deadline, with an optional `time`. A step or a `note`, here and
    // in sessions below, can hold links written [text](page.html#place).
    start: [
        { on: '2027-01-13', title: 'Kickoff and A1, in class', note: '2:00 to 4:30 pm, GH 3209.', steps: [
            'Bring a laptop, your BlazerID password, your Duo device and your GitHub username. No GitHub account? Make a free one at [github.com](https://github.com) first.',
            '[Create your Cheaha account](cheaha.html#account) in class. Cheaha is UAB’s computing cluster, where your code will run.',
            'If you do not have a computer that can run a web browser well, tell Dr. Bolding in class.',
            'Sign up for the weeks you will [lead a paper critique](grading.html#critiques).',
        ] },
        { by: '2027-01-15', title: 'Get set up', note: 'A1 is due the next Wednesday, so do this straight after the first class. Monday, January 18 is a holiday, and Dr. Bolding is away from January 19 to 21.', steps: [
            '[Get in to the class repository](github.html#start) on GitHub: accept the invitation the day it arrives by email, since it lapses after 7 days. Dr. Bolding needs your GitHub username before one can be sent, so text it if you have not given it in class.',
            '[Make your folder on GitHub](github.html#folder). This is where you hand everything in.',
            '[Sign in to Cheaha and make your course folder](cheaha.html#sign-in). Off campus, connect [the UAB VPN](cheaha.html#vpn) first.',
            '[Start Jupyter](cheaha.html#jupyter) and [set up Python](cheaha.html#python), or [start MATLAB](cheaha.html#matlab). New to both? Choose Python.',
            '[Run the A1 starter](cheaha.html#a1) as it is, until it prints its “Still to do” line.',
        ] },
        { by: '2027-01-20', time: '2:00 pm', title: 'Build A1, hand it in and report on it', steps: [
            'New to coding? Do [the tutorial](background/a1.html#building-it) named on the A1 page first.',
            'Read the two required papers on [the A1 page](background/a1.html), then do the three steps in [Building it](background/a1.html#building-it).',
            '[Hand in](github.html#weekly) your code, your figure and a README.',
            'Report on A1 in class. Dr. Bolding is away, so [you run this class yourselves](start.html#student-run). If your build does not work yet, hand in what you have, and come anyway to show what failed: saying so clearly earns credit.',
        ] },
        { by: '2027-01-27', time: '2:00 pm', title: 'Hand in A2 and report on it', steps: [
            'Read the two required papers on [the A2 page](background/a2.html), and bring one question about the second for the first [critique](grading.html#critiques).',
            '[Hand in](github.html#weekly) A2 the same way, with your first learning log entry, covering weeks 1 and 2.',
        ] },
    ],

    // Special classes. `title` replaces the class's heading, `note` is added
    // under it, `noReport: true` says no one reports that day, and
    // `noClass: true` marks a class day on which the class does not meet (so
    // nothing can launch or be reported that day).
    sessions: [
        { date: '2027-01-13', title: 'Kickoff', noReport: true,
          note: 'How the course runs, the overarching question and setting up your accounts, then the launch of A1. You sign up for the weeks you will lead a paper critique, and the class picks two volunteers for [January 20](start.html#student-run). What to bring is on [Start here](start.html).' },
        { date: '2027-01-20', title: 'Class run by the students',
          note: 'Dr. Bolding is away, and the class still meets: [you run it yourselves](start.html#student-run). A1 is due at 2:00 pm. [Joined late?](start.html#joined-late)' },
        { date: '2027-01-27', note: 'Your first learning log entry (log.md in your folder, covering weeks 1 and 2) is due by 2:00 pm. From then on, add an entry before class each Wednesday.' },
        { date: '2027-02-10', note: 'Your review paper topic is due by 2:00 pm: a short paragraph and two or three starting papers, in review.md in your folder.' },
        { date: '2027-02-24', note: 'Your review paper outline is due by 2:00 pm: the argument, the sections and the papers behind each, in review.md.' },
        { date: '2027-03-24', note: 'Your review paper is due by 2:00 pm, as review.pdf in your folder in the class repository.' },
        { date: '2027-04-14', note: 'Dr. Bolding assigns the layers, and the class settles the contract for each boundary between layers. Put a first saved run of your layer in your folder by Sunday, Apr 18, so your neighbors can test against it.' },
        { date: '2027-04-21', title: 'Last class' },
    ],

    // Demo day sits in the final exam week, outside the regular classes.
    demoDay: { start: '2027-04-26', end: '2027-04-30', title: 'Demo day',
               note: 'In final exam week, date to be confirmed. [10 minutes each](grading.html#demo-day) on your layer, the whole class system running, and what it says about the overarching question. Your final learning log is due by then.' },

    // The overarching question the whole course works on.
    question: 'How does a noisy, unreliable brain produce reliable behavior?',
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
          note: 'Where noise comes from at every level, from ion channels to behavior, and how the nervous system copes with it. The course question in one review, free in PMC (PMC2631351).' },
    ],

    thread: 'When is a model of the brain an explanation, and when is it only a prediction?',

    // The five modules, in order, each a layer of the one class system.
    // Every assignment uses the template: question, start (the starting
    // point), minimum (the deliverable that counts as success), stretch, show
    // (what to show on Wednesday). `light: true` marks a lighter assignment and
    // `scheduleNote` adds a line to the schedule on its launch day.
    // `path` is the page's "Read this first": the sections to read before
    // building (`read`) and to keep open while building (`build`), each
    // { at: a heading's id, why, intro: true for only its first part }. site.js
    // counts the minutes and marks the rest of the page optional. `primer`
    // (A11) names a page to read before the assignment, listed in the contents.
    modules: [
        {
            number: 1,
            title: 'Biophysics of axon and synapse',
            layer: 'The parts',
            summary: 'How a membrane and its channels turn current into spikes, how a synapse turns spikes back into current, and how much of the noise in a neuron is in the parts themselves.',
            assignments: [
                {
                    id: 'A1', launch: '2027-01-13', due: '2027-01-20',
                    scheduleNote: 'Get set up by Friday, Jan 15: see [Start here](start.html).',
                    title: 'An integrate-and-fire neuron and spike-timing reliability',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'the experiment you will repeat, and what it showed in real neurons.' },
                            { at: 'the-model', why: 'the voltage equation, the spike rule and the formula that checks your firing rates.' },
                            { at: 'try-it', why: 'switch the input and watch the raster, so you know what your own plots should look like.' },
                            { at: 'two-kinds-of-noise', intro: true, why: 'which noise stays the same on every trial and which must be new.' },
                        ],
                        build: [
                            { at: 'building-it', why: 'the three steps in order, each with a check to pass before the next, and the voltage line explained.' },
                        ],
                    },
                    question: 'Does a neuron fire at the same moments every time it gets the same input? Compare constant input with a frozen, fluctuating input, after Mainen and Sejnowski (1995).',
                    start: 'Starter code in Python or MATLAB, plus the live demo on the A1 page. The starter makes the two inputs (a constant current and a frozen noisy current), draws the rasters, and has a neuron whose voltage already moves the way it should. It cannot spike yet: that part is yours.',
                    minimum: 'A working integrate-and-fire neuron, in three small steps: give the starter\'s neuron its spike, then its refractory period, then measure how reliable its timing is with one number, the spread (standard deviation) of the first spike\'s time across trials. Show it with a raster of 20 repeated trials under constant input and under the same frozen noise on every trial.',
                    stretch: 'Write the whole neuron again from an empty file, voltage step included, and check that it fires at the same rates. Then measure reliability with the correlation measure on the A1 page, which uses every spike, and map reliability against the noise amplitude and the membrane time constant, or show which features of the input the spikes lock to.',
                    show: 'The two rasters side by side, and your reliability number for each.',
                    starter: { files: ["starter/a1/a1_starter.py", "starter/a1/a1_starter.m", "starter/a1/simulate_lif.m", "starter/a1/first_spike_spread.m", "starter/a1/reliability_corr.m", "starter/a1/make_constant_input.m", "starter/a1/make_frozen_input.m", "starter/a1/run_trials.m", "starter/a1/rate_theory.m", "starter/a1/plot_raster.m"], zip: "starter/a1/a1_matlab.zip", note: "No sample data: both inputs are made in the code. The MATLAB version keeps its helper functions, including the two you finish (simulate_lif.m and first_spike_spread.m), in their own files beside a1_starter.m." },
                    challenges: [
                        { title: "Measure how fast trials converge", text: "Start two copies of your neuron a little apart in voltage (0.5 mV, say), give them the same frozen input and no intrinsic noise, and measure how fast the gap between their voltages shrinks, as an exponential rate. Once both copies cross threshold in the same time step they reset together and the gap is exactly zero from then on, so measure the rate over the stretch before that (the gap is also zero for a moment when the copies spike less than 2 ms apart and both sit at reset, which does not count as merging), and average it over many pairs started at different moments of the input. Map that rate against the membrane time constant and the noise amplitude, and test whether it predicts the reliability you measure once the intrinsic noise is back on." },
                        { title: "Periodic input and locking", text: "Drive the neuron with a sine wave plus a constant offset instead of frozen noise, and map where in frequency and amplitude the spikes lock to the stimulus and where they do not. Brette and Guigon (2003) report that periodic currents, unlike aperiodic ones, can leave a model neuron with several stable responses that depend on where it starts: find a case (one spike every two cycles is a good place to look), and explain what it means for the reliability of a brain whose inputs are often rhythmic." },
                        { title: "A population that reads its input", text: "Give 50 neurons, each with its own intrinsic noise, the same frozen input over a 10 s trial, and reconstruct the input from their pooled spikes with a linear filter fitted on the first half and tested on the second. How does the reconstruction improve with the number of neurons? Then add to each neuron's input a private fluctuation of its own, fresh for that neuron, and see how the curve changes as the private part grows. Use the answer to say what single-neuron reliability buys a brain that has to act on its input." },
                    ],
                    readings: [
                        { required: true, authors: 'Mainen ZF, Sejnowski TJ', year: 1995, title: 'Reliability of spike timing in neocortical neurons',
                          source: 'Science 268:1503-1506', url: 'https://doi.org/10.1126/science.7770778',
                          note: 'The experiment A1 repeats in a model. Four pages; read it before you build.' },
                        { authors: 'Gerstner W, Kistler WM, Naud R, Paninski L', year: 2014, title: 'Neuronal Dynamics, section 1.3: Integrate-and-fire models',
                          source: 'Cambridge University Press', url: 'https://neuronaldynamics.epfl.ch/online/Ch1.S3.html', free: true,
                          note: 'The leaky integrate-and-fire model derived step by step, in a textbook that is free to read online.' },
                        { grad: true, authors: 'Schreiber S, Fellous JM, Whitmer D, Tiesinga P, Sejnowski TJ', year: 2003, title: 'A new correlation-based measure of spike timing reliability',
                          source: 'Neurocomputing 52-54:925-931', url: 'https://pmc.ncbi.nlm.nih.gov/articles/PMC2926980/', free: true,
                          note: 'Where the correlation measure on the A1 background page comes from.' },
                        { authors: 'Abbott LF', year: 1999, title: 'Lapicque\u2019s introduction of the integrate-and-fire model neuron (1907)',
                          source: 'Brain Research Bulletin 50:303-304', url: 'https://doi.org/10.1016/S0361-9230(99)00161-6',
                          note: 'Two pages of history: how old the model is, and what Lapicque actually proposed.' },
                        { authors: "Brette R, Guigon E", year: 2003, title: "Reliability of spike timing is a general property of spiking model neurons",
                          source: "Neural Computation 15:279-308", url: "https://doi.org/10.1162/089976603762552924",
                          note: "Why model neurons, the leaky integrate-and-fire included, fire reproducibly under aperiodic input but not under constant or periodic input. The theory behind A1's result, cited in the A1 background page's Going deeper and in the second challenge." },
                    ],
                },
                {
                    id: 'A2', launch: '2027-01-20', due: '2027-01-27',
                    title: 'Hodgkin-Huxley with stochastic channels on Cheaha',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why random channels matter in a small patch of membrane and average out in a big one.' },
                            { at: 'the-model', intro: true, why: 'the three currents that make a spike, and the gates that open and close them.' },
                            { at: 'try-it', why: 'slide the patch area and watch the first spike wander, which is what you will measure.' },
                            { at: 'from-gates-to-channels', intro: true, why: 'how smooth gates become a count of random channels, and how patch size enters.' },
                        ],
                        build: [
                            { at: 'building-it', intro: true, why: 'what each function in the starter does, and what the first run should print.' },
                            { at: 'random-channels-in-each-step', why: 'what happens inside hh_stochastic, and two ways to test it.' },
                            { at: 'measuring-jitter', why: 'the protocol, the jitter formula and the range of numbers to expect.' },
                        ],
                    },
                    question: 'When ion channels open and close at random, how big does a patch of membrane need to be before its spikes become dependable?',
                    start: 'A Hodgkin-Huxley model with a stochastic channel option, in the starter code.',
                    minimum: 'Voltage traces and spike-time jitter for a small and a large membrane patch under the same input.',
                    stretch: 'Sweep the number of channels and find where jitter stops mattering, or look for spontaneous spikes in the small patch.',
                    show: 'Small patch against large patch, the same input, and the jitter you measured.',
                    starter: { files: ["starter/a2/a2_starter.py", "starter/a2/a2_starter.m", "starter/a2/hh_params.m", "starter/a2/hh_rates.m", "starter/a2/hh_steady.m", "starter/a2/step_input.m", "starter/a2/hh_deterministic.m", "starter/a2/hh_stochastic.m", "starter/a2/binom_draw.m", "starter/a2/find_spikes.m", "starter/a2/first_spike_after.m", "starter/a2/plot_traces.m", "starter/a2/plot_raster.m"], zip: "starter/a2/a2_matlab.zip", note: "No data needed: the deterministic and stochastic-channel Hodgkin-Huxley models are given, and the MATLAB helper functions sit beside a2_starter.m in the same folder." },
                    challenges: [
                        { title: "Where in time the jitter is made", text: "Copy hh_stochastic and give it a noise window: inside the window the channel counts move by random draws as now, outside it they move by their expected numbers (count times probability, kept as real numbers), so the patch follows the smooth equations there. In a 300 µm² patch, slide a 0.5 ms window from 15 ms before the step to the first spike, and plot the first-spike jitter against the window's position. Check whether the windows' variances add up to the full-noise variance, as the first-order argument in the background page's Going deeper says they should, say when the jitter is made and how many sodium channels are open then, and whether that supports Schneidman, Freedman and Segev's claim." },
                        { title: "Check the noise against theory", text: "Write a voltage-clamped copy of hh_stochastic that holds V fixed and returns the open potassium fraction. Clamp at rest and at −50 mV, record a long run, and compare its variance and autocorrelation with p(1 − p)/N and the four-exponential formula in the background page's Going deeper. Then build a subunit-noise version (noise added to a smooth n, then raised to the fourth power) and show how far off its variance, its autocorrelation and the first-spike jitter it gives are." },
                        { title: "A spontaneous-firing law", text: "Hold patches from about 30 to 400 square micrometers at zero input for long enough to count at least a few dozen spontaneous spikes at each size (at the large end that means many simulated seconds, so leave it running), and fit how the rate falls with the number of channels. Test whether the logarithm of the rate falls linearly with N, as Chow and White's escape-over-a-barrier picture predicts, say where it does not, and use the fit to estimate the smallest patch that stays quiet for a whole second." },
                    ],
                    readings: [
                        { authors: "Hodgkin AL, Huxley AF", year: 1952, title: "A quantitative description of membrane current and its application to conduction and excitation in nerve",
                          source: "Journal of Physiology 117:500-544", url: "https://doi.org/10.1113/jphysiol.1952.sp004764", free: true,
                          note: "The paper the whole model comes from; read the summary and the sections where the n⁴ and m³h forms are chosen (with their four-particle reading of n⁴), since A2 turns those gates into random channels." },
                        { grad: true, authors: "Schneidman E, Freedman B, Segev I", year: 1998, title: "Ion channel stochasticity may be critical in determining the reliability and precision of spike timing",
                          source: "Neural Computation 10:1679-1703", url: "https://doi.org/10.1162/089976698300017089",
                          note: "A stochastic Hodgkin-Huxley patch that qualitatively reproduces Mainen and Sejnowski's result, and shows that the few channels open near threshold, not the total number, set the reliability and precision of spike timing." },
                        { authors: "Goldwyn JH, Shea-Brown E", year: 2011, title: "The what and where of adding channel noise to the Hodgkin-Huxley equations",
                          source: "PLoS Computational Biology 7:e1002247", url: "https://doi.org/10.1371/journal.pcbi.1002247", free: true,
                          note: "An open-access review of ways to simulate channel noise: the Markov chain model is the standard, some shortcuts (such as subunit noise) give the wrong amount of noise, and their MATLAB code is on ModelDB (138950); use it to check your method and numbers." },
                        { required: true, authors: "Gerstner W, Kistler WM, Naud R, Paninski L", year: 2014, title: "Neuronal Dynamics, section 2.2: Hodgkin-Huxley model",
                          source: "Cambridge University Press", url: "https://neuronaldynamics.epfl.ch/online/Ch2.S2.html", free: true,
                          note: "The deterministic Hodgkin-Huxley model explained step by step, free online; note that its Table 2.1 uses values fitted to cortical pyramidal neurons, not the squid values on the A2 background page." },
                        { authors: "Chow CC, White JA", year: 1996, title: "Spontaneous action potentials due to channel fluctuations",
                          source: "Biophysical Journal 71:3013-3021", url: "https://doi.org/10.1016/S0006-3495(96)79494-8", free: true,
                          note: "Reduces the stochastic Hodgkin-Huxley model to a one-dimensional bistable Langevin equation and treats a spontaneous spike as escape over a barrier, so the mean rate follows Kramers' formula; the source for the spontaneous-spike stretch and the A2 background page's Going deeper section." },
                        { authors: "Faisal AA, White JA, Laughlin SB", year: 2005, title: "Ion-channel noise places limits on the miniaturization of the brain's wiring",
                          source: "Current Biology 15:1143-1149", url: "https://doi.org/10.1016/j.cub.2005.05.056", free: true,
                          note: "Stochastic simulations of unmyelinated axons: below about 0.1 µm diameter, single spontaneously opening sodium channels set off spikes often enough to disrupt signaling, close to the 0.08 to 0.1 µm lower limit found in anatomical surveys." },
                    ],
                },
                {
                    id: 'A3', launch: '2027-01-27', due: '2027-02-03',
                    title: 'A probabilistic synapse with short-term depression',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why a synapse is unreliable, and what this assignment counts as reliable.' },
                            { at: 'the-model', intro: true, why: 'release as a coin toss at each synapse, and the chance that all of them fail.' },
                            { at: 'try-it', why: 'change the number of synapses and the input rate, and watch where the failures cross 1 percent.' },
                            { at: 'a-pool-that-runs-down', intro: true, why: 'the refill rule and the equation for depression, which you will code.' },
                        ],
                        build: [
                            { at: 'building-it', intro: true, why: 'the three things a synapse does at each spike, and how to go from one synapse to many.' },
                            { at: 'the-plots-to-make', why: 'the two plots of the minimum, and how to compute the curve for the first.' },
                            { at: 'where-the-pool-settles', why: 'the steady level to check your curves against, and the table of values.' },
                        ],
                    },
                    question: 'A single synapse often fails to release anything. How many synapses does it take to make transmission reliable?',
                    start: 'A model synapse with a release probability and a vesicle pool that runs down with use and recovers, in starter code that also makes regular and Poisson spike trains.',
                    minimum: 'The response of one synapse to a spike train, then the number of synapses needed for reliable transmission at 5 Hz and at 50 Hz. For now, reliable means a failure (no vesicle released at any synapse) on no more than 1 percent of presynaptic spikes.',
                    stretch: 'Show what depression does to a fast versus a slow input rate, and what that could be good for.',
                    show: 'The failure rate against the number of synapses, and what depression changes.',
                    starter: { files: ["starter/a3/a3_starter.py", "starter/a3/a3_starter.m", "starter/a3/a3_params.m", "starter/a3/regular_train.m", "starter/a3/poisson_train.m", "starter/a3/synapse.m", "starter/a3/plot_train_response.m", "starter/a3/plot_release_average.m", "starter/a3/plot_failures.m", "starter/a3/expected_release.m", "starter/a3/release_counts.m", "starter/a3/failure_fraction.m"], zip: "starter/a3/a3_matlab.zip", note: "No data files: everything is simulated, from the single-synapse model and the regular and Poisson trains in the starter." },
                    challenges: [
                        { title: "Synapses that differ", text: "Give each synapse its own release probability, drawn from a beta distribution with mean 0.5 and a standard deviation you vary from 0 to 0.3. Find how many synapses 1 percent failures needs at 5 Hz and at 50 Hz, with and without depression, in two ways: for a typical connection (the median over many drawn connections) and for the failure rate averaged over many drawn connections. Explain why the two answers differ without depression, and what depression changes. Which kind of synapses should a reliable connection be built from?" },
                        { title: "Reliable for the next neuron", text: "Feed the vesicles released by N synapses into the A1 integrate-and-fire neuron (membrane time constant 20 ms, threshold 15 mV above rest). Make each vesicle a jump w in a synaptic input that decays in 3 ms, as in Building it on the A3 background page, with w set so that 5 vesicles arriving together from rest just reach threshold. Count the presynaptic spikes that are followed by a postsynaptic spike within 10 ms, and find the N at which that misses on no more than 1 percent of presynaptic spikes at 5 Hz and at 50 Hz (you may need to go past 200). Compare it with the N that the course's one-vesicle criterion and the at-least-5-vesicles criterion in the background page's Going deeper give, and explain where summation over successive spikes helps at 50 Hz." },
                        { title: "The cheapest reliable connection", text: "Charge one unit of energy for every vesicle released and b units per second for keeping each synapse. With depression on, find the release probability and the number of synapses that reach 1 percent failures at 5 Hz for the least energy per second, for b from 0 up to a few units. How much does the vesicle cost alone depend on the release probability, and why? Does your answer favor the low release probabilities seen in cortex? If not, what does Levy and Baxter's (2002) argument that failures save energy count that yours does not?" },
                    ],
                    readings: [
                        { grad: true, authors: "del Castillo J, Katz B", year: 1954, title: "Quantal components of the end-plate potential",
                          source: "Journal of Physiology 124:560-573", url: "https://doi.org/10.1113/jphysiol.1954.sp005129", free: true,
                          note: "The classic paper showing at the frog neuromuscular junction that transmitter is released in random quanta, and that with release lowered some impulses release none at all: the failures A3 counts." },
                        { required: true, authors: "Allen C, Stevens CF", year: 1994, title: "An evaluation of causes for unreliability of synaptic transmission",
                          source: "Proceedings of the National Academy of Sciences of the USA 91:10380-10383", url: "https://doi.org/10.1073/pnas.91.22.10380", free: true,
                          note: "Using minimal stimulation in rat hippocampal slices, where more than half of the spikes reaching CA1 synapses evoke nothing, it rules out stimulation, conduction and temperature artifacts and concludes that probabilistic release is the main cause." },
                        { authors: "Tsodyks MV, Markram H", year: 1997, title: "The neural code between neocortical pyramidal neurons depends on neurotransmitter release probability",
                          source: "Proceedings of the National Academy of Sciences of the USA 94:719-723", url: "https://doi.org/10.1073/pnas.94.2.719", free: true,
                          note: "The source of the depression model on the A3 background page, tested against paired recordings from neocortical pyramidal neurons, with the argument that release probability decides whether a synapse passes firing rates or synchrony. Equations 1 and 3 were misprinted; the corrected ones are in PNAS 94:5495 (free in PMC, PMC56129)." },
                        { authors: "Abbott LF, Varela JA, Sen K, Nelson SB", year: 1997, title: "Synaptic depression and cortical gain control",
                          source: "Science 275:220-224", url: "https://doi.org/10.1126/science.275.5297.221",
                          note: "For the stretch goal: depression acts as gain control, so equal percentage changes in rate on fast and slow inputs give equal postsynaptic responses." },
                        { authors: "Markram H, Lübke J, Frotscher M, Roth A, Sakmann B", year: 1997, title: "Physiology and anatomy of synaptic connections between thick tufted pyramidal neurones in the developing rat neocortex",
                          source: "Journal of Physiology 500:409-440", url: "https://doi.org/10.1113/jphysiol.1997.sp022031", free: true,
                          note: "The A3 background page compares your answer with this paper's figures. It found 4 to 8 contacts per connection and failures averaging 14 percent (0 to 73 percent across connections), from paired recordings in slices from rats 14 to 16 days old. Its Going deeper uses this paper's median response CV of 0.41." },
                        { authors: "Levy WB, Baxter RA", year: 2002, title: "Energy-efficient neuronal computation via quantal synaptic failures",
                          source: "Journal of Neuroscience 22:4746-4755", url: "https://doi.org/10.1523/JNEUROSCI.22-11-04746.2002", free: true,
                          note: "The argument that synaptic failures can make a neuron more energy efficient for the information it computes. For the report-out question on why cortex uses unreliable synapses, and the third challenge." },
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
                    id: 'A4', launch: '2027-02-03', due: '2027-02-10',
                    title: 'A retina-style linear-nonlinear model on natural images',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why sending less of the image could be the efficient thing to do.' },
                            { at: 'what-natural-images-look-like-to-a-statistician', why: 'how an image\'s power falls with spatial frequency, and why that means redundancy.' },
                            { at: 'the-linear-nonlinear-model', why: 'the center-surround filter, its gain at each frequency, and the starting values.' },
                            { at: 'try-it', why: 'move the surround weight and watch the flat band you will look for in your own images.' },
                        ],
                        build: [
                            { at: 'building-it', intro: true, why: 'where to get the images, and the steps for your power_spectrum function.' },
                            { at: 'applying-the-model', why: 'filtering every image, comparing the spectra, and choosing a rule for flat.' },
                            { at: 'the-nonlinearity', why: 'what the starter\'s rectify and rank_transform functions do.' },
                        ],
                    },
                    question: 'Why does the retina throw so much of the image away, and could that be the efficient thing to do?',
                    start: 'Olshausen and Field’s ten unwhitened natural images (IMAGES_RAW.mat, linked below) or photos from your own phone, and starter code that loads them and builds a center-surround filter followed by a nonlinearity.',
                    minimum: 'A linear-nonlinear model applied to natural images, showing how center-surround filtering flattens the power spectrum over the frequencies it covers, with the band where the output is flat and the rule you used to call it flat.',
                    stretch: 'Add noise and find the filter that is best for each noise level, as efficient coding predicts.',
                    show: 'An image before and after the model, and its power spectrum before and after.',
                    data: { label: 'IMAGES_RAW.mat, on the Redwood Center’s sparse coding page', href: 'https://www.rctn.org/bruno/sparsenet/', note: 'Ten 512 by 512 natural scenes before whitening: the raw versions of the images Olshausen and Field (1996) whitened and learned from. Download IMAGES_RAW.mat, not IMAGES.mat, which is already whitened.' },
                    starter: { files: ["starter/a4/a4_starter.py", "starter/a4/a4_starter.m", "starter/a4/a4_params.m", "starter/a4/load_images.m", "starter/a4/load_photo.m", "starter/a4/synthetic_image.m", "starter/a4/dog_kernel.m", "starter/a4/filter_image.m", "starter/a4/rectify.m", "starter/a4/rank_transform.m", "starter/a4/power_spectrum.m", "starter/a4/plot_kernel.m", "starter/a4/plot_before_after.m", "starter/a4/plot_spectra.m"], zip: "starter/a4/a4_matlab.zip", note: "No sample data is included. Put IMAGES_RAW.mat (linked below) or a photos folder beside the starter. If neither is there, it runs on a synthetic 1/f image that is clearly labeled as such." },
                    challenges: [
                        { title: "Which stage does the decorrelating?", text: "Following Pitkow and Meister (2012), measure the correlation coefficient between two model cells' responses as a function of how far apart they are (1 to 20 pixels). Do it at three stages: the input s, the linear drive g, and the rectified ON output as you raise the threshold θ from 0 to 2 standard deviations of g. Work out how much of the decorrelation comes from the filter and how much from the threshold. Then add white noise to the image before the model and compare the noisy output with the clean one at each θ. Does a steep threshold, which discards most of the signal, still pay its way?" },
                        { title: "Flat is not independent", text: "Whitening removes only pairwise correlations. In Python (or MATLAB), write a small ICA or sparse-coding learner for 12 by 12 patches of IMAGES_RAW.mat, taken after your center-surround filter. Show that it finds localized, oriented filters like those of Olshausen and Field (1996). Then compare the kurtosis of those filters' outputs with the kurtosis of the difference-of-Gaussians output, and say what higher-order structure the flat spectrum hid." },
                        { title: "Spectra by orientation", text: "Split the 2D power spectrum into orientation wedges, for example 30 degrees wide, and fit α and A separately for horizontal, vertical and oblique frequencies. Do this for IMAGES_RAW.mat and for phone photos of buildings. Design the best whitening filter for each set. Then measure how much a circular center-surround filter loses against an oriented one, as how far its output spectrum departs from flat across orientations within the band. Does that loss matter more for the natural scenes or for the city?" },
                    ],
                    readings: [
                        { authors: "Field DJ", year: 1987, title: "Relations between the statistics of natural images and the response properties of cortical cells",
                          source: "Journal of the Optical Society of America A 4:2379-2394", url: "https://doi.org/10.1364/josaa.4.002379",
                          note: "The measurement A4 repeats: in six natural images the amplitude spectrum falls as about 1/f, the redundancy a retinal filter can remove (most of the paper then turns to cortical codes)." },
                        { grad: true, authors: "Atick JJ, Redlich AN", year: 1992, title: "What does the retina know about natural scenes?",
                          source: "Neural Computation 4:196-210", url: "https://doi.org/10.1162/neco.1992.4.2.196",
                          note: "The efficient-coding theory behind the stretch goal: the best retinal filter whitens the image spectrum up to the frequency where noise takes over, and becomes a low-pass blur as noise grows." },
                        { required: true, authors: "Dan Y, Atick JJ, Reid RC", year: 1996, title: "Efficient coding of natural scenes in the lateral geniculate nucleus: experimental test of a computational theory",
                          source: "Journal of Neuroscience 16:3351-3362", url: "https://doi.org/10.1523/JNEUROSCI.16-10-03351.1996", free: true,
                          note: "The experimental test, in time rather than space: cat LGN responses to natural movies had nearly flat temporal power spectra (3 to 15 Hz), as whitening predicts, and the cells' linear filters largely accounted for it." },
                        { authors: "Pitkow X, Meister M", year: 2012, title: "Decorrelation and efficient coding by retinal ganglion cells",
                          source: "Nature Neuroscience 15:628-635", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC3725273/", free: true,
                          note: "The complication: in salamander and macaque retina, ganglion cell spikes are decorrelated mostly by nonlinear processing, chiefly a steep threshold, rather than by the center-surround filter, so read it before you credit your linear stage with everything." },
                        { authors: "Olshausen BA, Field DJ", year: 1996, title: "Emergence of simple-cell receptive field properties by learning a sparse code for natural images",
                          source: "Nature 381:607-609", url: "https://doi.org/10.1038/381607a0",
                          note: "The source of IMAGES_RAW.mat. A sparse code learned from whitened natural images gives localized, oriented, bandpass filters like V1 simple cells, which is the structure a flat spectrum leaves behind. Cited in the A4 background page's Going deeper and Building it, step 1." },
                        { authors: "Ruderman DL, Bialek W", year: 1994, title: "Statistics of natural images: Scaling in the woods",
                          source: "Physical Review Letters 73:814-817", url: "https://doi.org/10.1103/PhysRevLett.73.814",
                          note: "Scale invariance of natural image statistics, measured in photographs of woods. The A4 background page's Going deeper cites it for the scaling argument about 1/f² spectra." },
                    ],
                },
                {
                    id: 'A5', launch: '2027-02-10', due: '2027-02-17',
                    title: 'A cochlear filter bank, phase locking and a Jeffress circuit',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why the two ears hear a sound at different times, and why noisy spikes make that hard to use.' },
                            { at: 'stage-2-phase-locked-spikes', why: 'how each frequency band of your voice, called a channel, becomes spikes, and how vector strength scores them.' },
                            { at: 'stage-3-the-jeffress-circuit', why: 'how a row of coincidence detectors measures the time difference.' },
                            { at: 'try-it', why: 'move the direction and the number of fibers, so you know what a working circuit looks like.' },
                        ],
                        build: [
                            { at: 'stage-1-the-cochlear-filter-bank', why: 'what the starter\'s filter bank does to your voice, and what a cochleagram shows.' },
                            { at: 'from-time-difference-to-direction', why: 'the formula your estimate_direction function turns around, and the table of starting values.' },
                            { at: 'building-it', why: 'recording your voice, and fast ways to make the spikes and count the coincidences.' },
                        ],
                    },
                    question: 'How does the auditory system time sounds finely enough to tell where they come from?',
                    start: 'Recordings of your own voice from a phone or laptop microphone, and starter code that runs a gammatone filter bank on your recording and draws the result as a cochleagram, and that places a sound at the two ears with the time difference its direction gives.',
                    minimum: 'Your own voice through the given filter bank, then your own model fibers whose spikes phase lock to each channel, measured with vector strength, and your own Jeffress delay-line circuit that counts coincidences and recovers the direction of a sound from the time difference between two ears.',
                    stretch: 'Make it work in noise or with two sound sources at once.',
                    show: 'Your voice as the filter bank sees it, the phase locking of your fibers, and your circuit pointing to the source.',
                    task: { label: 'Record your voice', href: 'tasks/a5.html' },
                    starter: { files: ["starter/a5/a5_starter.py", "starter/a5/a5_starter.m", "starter/a5/read_wav.m", "starter/a5/resample_fft.m", "starter/a5/loudest_segment.m", "starter/a5/erb_space.m", "starter/a5/gammatone_kernel.m", "starter/a5/filter_bank.m", "starter/a5/itd_of_azimuth.m", "starter/a5/delay_signal.m", "starter/a5/pure_tone.m", "starter/a5/make_spikes.m", "starter/a5/vector_strength.m", "starter/a5/coincidence_counts.m", "starter/a5/estimate_direction.m", "starter/a5/plot_cochleagram.m", "starter/a5/plot_channel_raster.m", "starter/a5/plot_detectors.m", "starter/a5/a5_sample_vowel.wav"], zip: "starter/a5/a5_matlab.zip", note: "The sample is a synthetic vowel, so the code runs before you record your own a5_voice.wav." },
                    challenges: [
                        { title: "A two-channel readout", text: "Replace peak picking with the readout McAlpine and colleagues proposed. Give each channel two detectors, with internal delays of plus and minus an eighth of a cycle of its center frequency (best delays that fall outside the head's range in the lowest channels), sum each side over the channels below 1.5 kHz, and read the ITD from the balance, left minus right over their sum, through a calibration curve you measure with known ITDs. Find the range of directions over which the balance changes steadily with ITD, then compare its error with the Jeffress peak inside that range, and near the midline in particular, as you cut the number of fibers. Which design gets more reliable behavior out of the same noisy spikes, and where?" },
                        { title: "Spiking coincidence detectors", text: "Replace the counting detectors with the leaky integrate-and-fire neuron from A1, one per channel and delay, driven by that channel's pooled fibers from each ear through brief synaptic currents, with a membrane time constant well under a millisecond and a threshold one ear alone cannot reach. Measure how the time constant and the threshold set the effective coincidence window and the direction error, and find where the neuron stops counting coincidences and starts just summing its input." },
                        { title: "Your model's ten microseconds", text: "Run many fresh trials at ITD 0 and at small ITDs (5 to 50 µs), build a psychometric curve of how often the circuit says left, and find the model's just-noticeable ITD (the ITD called left on 75 percent of trials) as a function of fibers per channel. Compare it with the 444 over the square root of N microseconds in the background page's Going deeper, counting N as the spikes per ear in the channels that carry the timing, and with the 10 µs that listeners hear." },
                    ],
                    readings: [
                        { required: true, authors: "Jeffress LA", year: 1948, title: "A place theory of sound localization",
                          source: "Journal of Comparative and Physiological Psychology 41:35-39", url: "https://doi.org/10.1037/h0061495",
                          note: "The five-page proposal of delay lines and coincidence detectors that A5 builds; read it for the circuit diagram and the idea of a place code for time." },
                        { authors: "Carr CE, Konishi M", year: 1990, title: "A circuit for detection of interaural time differences in the brain stem of the barn owl",
                          source: "Journal of Neuroscience 10:3227-3246", url: "https://doi.org/10.1523/JNEUROSCI.10-10-03227.1990", free: true,
                          note: "The evidence that the barn owl's nucleus laminaris works as a Jeffress circuit; look at how spike arrival time changes with depth (about 160 µs across the nucleus) and how the neurons respond when an imposed ITD cancels that difference." },
                        { grad: true, authors: "McAlpine D, Jiang D, Palmer AR", year: 2001, title: "A neural code for low-frequency sound localization in mammals",
                          source: "Nature Neuroscience 4:396-401", url: "https://doi.org/10.1038/86049",
                          note: "The challenge to a Jeffress map in mammals: in the guinea pig inferior colliculus, best delays lie outside the head's range and the steepest slopes sit near the midline, which suggests a two-channel code; you need it for the explanation-versus-prediction question." },
                        { authors: "Grothe B, Pecka M", year: 2014, title: "The natural history of sound localization in mammals: a story of neuronal inhibition",
                          source: "Frontiers in Neural Circuits 8:116", url: "https://doi.org/10.3389/fncir.2014.00116", free: true,
                          note: "An open-access review arguing that birds and mammals evolved spatial hearing separately, and why precisely timed inhibition matters in mammalian ITD coding." },
                        { authors: "Glasberg BR, Moore BCJ", year: 1990, title: "Derivation of auditory filter shapes from notched-noise data",
                          source: "Hearing Research 47:103-138", url: "https://doi.org/10.1016/0378-5955(90)90170-t",
                          note: "Where the ERB formula behind the starter's filter bank comes from; read the section with the new formulae for how the auditory filter's width changes with frequency." },
                        { authors: "Harper NS, McAlpine D", year: 2004, title: "Optimal neural population coding of an auditory spatial cue",
                          source: "Nature 430:682-686", url: "https://doi.org/10.1038/nature02768",
                          note: "Asks which layout of best delays codes the ITDs an animal meets most accurately, and finds two subpopulations outside the head's range for small heads and low frequencies but a spread within the range for large heads and high frequencies (for humans the switch is near 400 Hz); the quantitative version of the peak-or-slope argument in the A5 background page's Going deeper." },
                    ],
                },
                {
                    id: 'A6', launch: '2027-02-17', due: '2027-02-24',
                    title: 'Decoding a stimulus from a noisy population',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why many noisy neurons can beat one, and what might stop them from getting better.' },
                            { at: 'the-model', why: 'the tuning curve, the random spike counts, and the starting values.' },
                            { at: 'try-it', why: 'add neurons one step at a time, then switch to Input noise and watch the error curve you will make.' },
                            { at: 'the-population-vector', why: 'the decoder the starter gives you, in one formula.' },
                        ],
                        build: [
                            { at: 'the-best-any-decoder-can-do', why: 'what the bound on your plot means, and the Fisher information it is worked out from.' },
                            { at: 'input-noise', why: 'how to give the whole population the same shift, and the curve to expect.' },
                            { at: 'building-it', why: 'the four steps of each trial, and values to check your curves against.' },
                        ],
                    },
                    question: 'Single neurons are noisy. How many does it take to read out a stimulus reliably?',
                    start: 'A population of model neurons with tuning curves and noisy spike counts, and a population vector decoder that already decodes one trial, to build on.',
                    minimum: 'Decoding the stimulus from one trial of population activity (the given population vector is enough), then your own code that decodes many trials and measures the error against the number of neurons, first with independent noise in each neuron and then with a little noise in the stimulus that the whole population sees, which sets a floor that no number of neurons can get below.',
                    stretch: 'Compare two decoders, or give the neurons correlated noise of another kind and find which correlations set a floor and which do not.',
                    show: 'Decoding error against population size with and without the shared noise, and where and why it stops getting better.',
                    starter: { files: ["starter/a6/a6_starter.py", "starter/a6/a6_starter.m", "starter/a6/a6_params.m", "starter/a6/decode_trials.m", "starter/a6/draw_counts.m", "starter/a6/fisher_information.m", "starter/a6/plot_error_curve.m", "starter/a6/plot_trial.m", "starter/a6/poisson_draw.m", "starter/a6/population_vector.m", "starter/a6/preferred_directions.m", "starter/a6/tuning_curves.m", "starter/a6/wrap_angle.m"], zip: "starter/a6/a6_matlab.zip", note: "No data files: the population, its Poisson counts and the population vector decoder are all simulated in the starter." },
                    challenges: [
                        { title: "Learn the readout instead of being given it", text: "Train a linear decoder (regress cos θ and sin θ on the counts) on a set of training trials with input noise and shared gain, then test it on held-out trials. How many training trials does it need, as N grows, before its error comes near the floor, the square root of σδ² plus one over the Fisher information? Would a brain that has to learn its readout from experience ever reach the bound?" },
                        { title: "Find a differential correlation hidden under a big one", text: "Give the population 2 degrees of input noise and a shared gain with a standard deviation of 0.2 (any wider, and clipping the gain at 0 leaves trials with almost no spikes, which spoil the RMS error), then, at one fixed direction, compute the pairwise noise correlations each one produces and show which dominates. Using only simulated responses, recover σδ by fitting I(N) = N I₁ / (1 + σδ² N I₁) to 1/(RMS error)² of your decoder on evenly spaced subsets of neurons (every second one, every fourth and so on, because uneven spacing biases the population vector), in the spirit of Moreno-Bote and colleagues' point that simple decoders can detect what pairwise correlations hide, and say how many neurons and trials the fit needs." },
                        { title: "A monkey that is no better than one neuron", text: "Turn the model into a fine discrimination task, θ against θ plus a small step, and compute the threshold of one neuron (from its count distributions, as Britten and colleagues did) and of the whole population read out by your decoder. Find the input noise for which pooling 1,000 neurons beats one neuron by only a factor of 2 or 3, and say what that implies about where the noise that limits behavior comes from." },
                    ],
                    readings: [
                        { required: true, authors: "Georgopoulos AP, Schwartz AB, Kettner RE", year: 1986, title: "Neuronal population coding of movement direction",
                          source: "Science 233:1416-1419", url: "https://doi.org/10.1126/science.3749885",
                          note: "The original population vector: broadly tuned motor cortex cells, each adding an arrow along its preferred direction weighted by its change in firing, together point where the arm moves, which is the decoder the starter gives you." },
                        { authors: "Seung HS, Sompolinsky H", year: 1993, title: "Simple models for reading neuronal population codes",
                          source: "Proceedings of the National Academy of Sciences of the USA 90:10749-10753", url: "https://doi.org/10.1073/pnas.90.22.10749", free: true,
                          note: "Uses maximum likelihood and Fisher information as the benchmark for reading a population and shows the population vector is clearly worse for narrow tuning but close for broad tuning, which is the comparison in the stretch goal." },
                        { grad: true, authors: "Zohary E, Shadlen MN, Newsome WT", year: 1994, title: "Correlated neuronal discharge rate and its implications for psychophysical performance",
                          source: "Nature 370:140-143", url: "https://doi.org/10.1038/370140a0",
                          note: "Pairs of MT neurons recorded together had weakly correlated spike counts (0.12 on average), and the paper's analysis shows how even that much shared noise limits what a plain average of more neurons can gain, a claim later work refined (see Going deeper on the A6 background page). The vertical axis of Fig. 3a is misprinted: it should run from 1.0 to 10, not 0.1 to 10 (erratum, Nature 371:358)." },
                        { authors: "Kohn A, Coen-Cagli R, Kanitscheider I, Pouget A", year: 2016, title: "Correlations and neuronal population information",
                          source: "Annual Review of Neuroscience 39:237-256", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC5137197/", free: true,
                          note: "A readable review of the debate since Zohary: which kinds of correlation limit information (differential correlations) and which do not, so read it before making your noise correlated." },
                        { authors: "Moreno-Bote R, Beck J, Kanitscheider I, Pitkow X, Latham P, Pouget A", year: 2014, title: "Information-limiting correlations",
                          source: "Nature Neuroscience 17:1410-1417", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC4486057/", free: true,
                          note: "Shows that the only correlations that cap what a large population can tell you are differential correlations, noise along the direction the response moves when the stimulus changes; the input noise in your minimum is exactly that kind, and the paper explains why such correlations are small and hard to see in pairs of neurons." },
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
                    id: 'A7', launch: '2027-02-24', due: '2027-03-03',
                    title: 'Your own reaction times and a drift-diffusion model',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why a decision adds up noisy evidence before it commits.' },
                            { at: 'the-model', why: 'what the drift, the bound and the non-decision time mean, the two formulas, and values to check a simulation against.' },
                            { at: 'try-it', why: 'move the drift, then the bound, and see what each does to the model\'s speed and its errors.' },
                            { at: 'simulate-the-model', why: 'the one line the starter\'s simulator repeats at every step; your fit runs that simulator hundreds of times.' },
                        ],
                        build: [
                            { at: 'collect-your-data', why: 'how many trials to run, and how hard to make them.' },
                            { at: 'fit-it-a-quick-estimate', why: 'the formulas for your first function, ez_diffusion.' },
                            { at: 'fit-it-the-whole-distribution', why: 'the bins, the score and the search for your second function, fit_ddm.' },
                        ],
                    },
                    question: 'Can one simple model explain both how fast and how accurately you decide?',
                    start: 'A short browser reaction-time task to run on yourself, and starter code for a drift-diffusion model.',
                    minimum: 'Your own reaction times and accuracy at two or more levels of difficulty, fitted with a drift-diffusion model that has one drift for each level and shares the bound and the non-decision time.',
                    stretch: 'Change the instructions (speed against accuracy) and see which parameter of the model moves.',
                    show: 'Your reaction-time distributions with the model laid over them.',
                    task: { label: 'The reaction-time task', href: 'tasks/a7.html' },
                    starter: { files: ["starter/a7/a7_starter.py", "starter/a7/a7_starter.m", "starter/a7/load_rt.m", "starter/a7/clean_trials.m", "starter/a7/summarize_rt.m", "starter/a7/ddm_pc.m", "starter/a7/ddm_tdec.m", "starter/a7/simulate_ddm.m", "starter/a7/rt_quantiles.m", "starter/a7/bin_counts.m", "starter/a7/hist_props.m", "starter/a7/plot_summary.m", "starter/a7/plot_rt_distributions.m", "starter/a7/ez_diffusion.m", "starter/a7/fit_ddm.m", "starter/a7/a7_sample_rt.csv"], zip: "starter/a7/a7_matlab.zip", note: "Includes a7_sample_rt.csv, 416 trials from a simulated drift-diffusion observer with known parameters (speed and accuracy blocks, two levels), so the starter runs before you have your own data. The MATLAB version keeps its helper functions in their own files beside a7_starter.m, among them the two you fill in, ez_diffusion.m and fit_ddm.m." },
                    challenges: [
                        { title: "How efficient are you?", text: "Use the task's three levels, spread wide (for example 52%, 57% and 64%), and fit one drift per level with a shared bound and non-decision time. Compare your (v/s)² at each level with the ideal observer's 6(2p − 1)²/(p(1 − p)) per refresh from the background page's Going deeper, and plot your efficiency against level: does it stay nearly constant, as it would if the noise you add, counted in dots, were the same at every level, or does it change as the signal gets stronger, as it would if that noise grew with the evidence?" },
                        { title: "Slow errors and fast errors", text: "Add trial-to-trial variability in the drift and in the starting point to the simulator and fit both to your error reaction times. Use parameter recovery on simulated data the size of yours to show whether your data can tell the two kinds of variability apart, or only their net effect." },
                        { title: "Was your bound the best one?", text: "The reward rate is the proportion correct divided by the time per trial: the decision time, plus the non-decision time, plus D, the pause between trials (about 1.05 s in this task: 0.45 s of feedback and a 0.4 to 0.8 s wait). Because your levels are mixed within each block, one bound serves them all: using the page's formulas for the proportion correct and the decision time, find the single bound that maximizes the reward rate averaged over your levels, at your fitted drifts and non-decision time (Bogacz and colleagues, 2006). Compare it with the bounds you fitted under each instruction: is your caution near the optimum, and which instruction comes closer?" },
                    ],
                    readings: [
                        { authors: "Ratcliff R", year: 1978, title: "A theory of memory retrieval",
                          source: "Psychological Review 85:59-108", url: "https://doi.org/10.1037/0033-295X.85.2.59",
                          note: "The paper that introduced the diffusion model, as part of a theory of recognition memory, with drift that varies from trial to trial and fits to accuracy, error latencies and whole reaction-time distributions; read it for the model, not the memory theory." },
                        { required: true, authors: "Ratcliff R, McKoon G", year: 2008, title: "The diffusion decision model: theory and data for two-choice decision tasks",
                          source: "Neural Computation 20:873-922", url: "https://pmc.ncbi.nlm.nih.gov/articles/PMC2474742/", free: true,
                          note: "The standard free review: what each parameter means, and experiments in which difficulty moves the drift and speed or accuracy instructions move the bound, as A7 asks you to test on yourself. It runs 50 pages: read the parts on the model and on the experiments that vary difficulty and speed against accuracy, and skim the rest." },
                        { authors: "Wagenmakers EJ, van der Maas HLJ, Grasman RPPP", year: 2007, title: "An EZ-diffusion model for response time and accuracy",
                          source: "Psychonomic Bulletin & Review 14:3-22", url: "https://doi.org/10.3758/bf03194023",
                          note: "Where the EZ formulas on the A7 background page come from: three summary numbers per condition give drift, bound and non-decision time with no fitting, a quick first estimate for your own data." },
                        { grad: true, authors: "Roitman JD, Shadlen MN", year: 2002, title: "Response of neurons in the lateral intraparietal area during a combined visual discrimination reaction time task",
                          source: "Journal of Neuroscience 22:9475-9489", url: "https://doi.org/10.1523/JNEUROSCI.22-21-09475.2002", free: true,
                          note: "LIP neurons that ramp faster for stronger motion and reach a common level before the response, the main evidence that the brain might accumulate evidence to a bound." },
                        { authors: "Wang XJ", year: 2002, title: "Probabilistic decision making by slow reverberation in cortical circuits",
                          source: "Neuron 36:955-968", url: "https://doi.org/10.1016/s0896-6273(02)01092-9", free: true,
                          note: "A biophysical network model in which slow recurrent excitation through NMDA receptors integrates evidence over hundreds of milliseconds and produces a choice, one answer to how a brain of leaky 20 ms membranes could act as the model's integrator." },
                        { authors: "Bogacz R, Brown E, Moehlis J, Holmes P, Cohen JD", year: 2006, title: "The physics of optimal decision making: a formal analysis of models of performance in two-alternative forced-choice tasks",
                          source: "Psychological Review 113:700-765", url: "https://doi.org/10.1037/0033-295X.113.4.700",
                          note: "Shows that five of the six models of two-choice decisions it analyzes reduce to the drift-diffusion model, the continuous form of the sequential probability ratio test, derives its accuracy and decision time, and finds the bound that maximizes reward rate; the long version of the A7 background page's Going deeper." },
                    ],
                },
                {
                    id: 'A8', launch: '2027-03-03', due: '2027-03-10',
                    title: 'Bayesian combination of vision and hearing',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why your eyes usually win, and when your ears should.' },
                            { at: 'the-model', intro: true, why: 'how two noise levels give the weights and the combined spread.' },
                            { at: 'testing-the-weights-a-small-conflict', why: 'why the light and the sound are set apart, and how a slope shows your visual weight.' },
                            { at: 'try-it', why: 'blur the light, and see the two plots you will make.' },
                        ],
                        build: [
                            { at: 'collect-your-data', why: 'how to set up and run the light-and-sound task.' },
                            { at: 'estimate-each-senses-noise', why: 'how to turn your clicks into one noise level for each sense, for estimate_sigma.' },
                            { at: 'make-the-prediction-and-compare', why: 'how to measure the combined spread, what the two plots show, and what the error bars mean.' },
                        ],
                    },
                    question: 'When your eyes and ears disagree about where something is, do you weigh them the way a Bayesian observer would?',
                    start: 'A browser task that flashes a light and plays a sound at nearby places, and starter code with a Bayesian observer and the error bars done for you.',
                    minimum: 'Your own localization with vision alone, hearing alone, and both, compared with the Bayesian prediction for the combined case.',
                    stretch: 'Blur the visual target and test whether your weighting shifts toward hearing as the model predicts.',
                    show: 'Prediction against your own data for the combined condition.',
                    task: { label: 'The light-and-sound task', href: 'tasks/a8.html' },
                    starter: { files: ["starter/a8/a8_starter.py", "starter/a8/a8_starter.m", "starter/a8/load_trials.m", "starter/a8/bayes_weights.m", "starter/a8/bayes_predict.m", "starter/a8/simulate_observer.m", "starter/a8/estimate_sigma.m", "starter/a8/measure_combined.m", "starter/a8/bootstrap_cis.m", "starter/a8/plot_raw.m", "starter/a8/plot_spreads.m", "starter/a8/plot_conflict.m", "starter/a8/plot_weights.m", "starter/a8/errbar_ci.m", "starter/a8/blur_colors.m", "starter/a8/a8_sample_localization.csv"], zip: "starter/a8/a8_matlab.zip", note: "Includes a8_sample_localization.csv, 548 trials (8 practice, 540 main) from a simulated optimal observer at three blur levels, in exactly the task's format and design, so the code runs before you collect your own data." },
                    challenges: [
                        { title: "Measure your click noise and take it out", text: "Copy the task page and add a condition with a steady, visible dot that stays on until you click, so that its spread is your click noise alone. Subtract that variance from every measured variance, the combined one included, before you predict, and see whether a mismatch in your weights or your combined spread goes away. The background page's Going deeper works the effect out for a sharp light and a click noise of 3 degrees; put your own click noise in its formula to see how large an effect to expect." },
                        { title: "When do the light and the sound stop being one event?", text: "In your own copy of the task, add conflicts up to 10 or 15 degrees (a wide monitor helps) and ask where the sound came from rather than where the event was. Fit the causal-inference observer of Körding and colleagues (2007) with your measured visual and auditory spreads held fixed, the width of its prior over positions set from the range of places the task used (with a flat prior the model hardly ever infers two causes), and the prior probability of a common cause free, and show where and how fast the sound's pull toward the light falls away from the simple model's straight line." },
                        { title: "Does your brain re-estimate reliability on every trial?", text: "The rows of your file are in the order you ran them, so with blurred lights in the run you can split the combined trials by the blur of the last light you saw before them. Test whether your visual weight depends only on the current light's blur, as the model assumes, or also on recent history, say how large a difference your trial counts could detect, and say what each answer would mean for how a noisy brain learns how noisy its own senses are." },
                    ],
                    readings: [
                        { required: true, authors: "Ernst MO, Banks MS", year: 2002, title: "Humans integrate visual and haptic information in a statistically optimal fashion",
                          source: "Nature 415:429-433", url: "https://doi.org/10.1038/415429a",
                          note: "The classic test of reliability-weighted cue combination, and exactly the logic of A8: measure each sense alone, predict the combined weights and precision with nothing left to fit, and compare." },
                        { authors: "Alais D, Burr D", year: 2004, title: "The ventriloquist effect results from near-optimal bimodal integration",
                          source: "Current Biology 14:257-262", url: "https://doi.org/10.1016/j.cub.2004.01.029",
                          note: "The audiovisual localization experiment A8 repeats on yourself. Its blurred visual targets, where sound comes to dominate vision, are the stretch goal." },
                        { grad: true, authors: "Körding KP, Beierholm U, Ma WJ, Quartz S, Tenenbaum JB, Shams L", year: 2007, title: "Causal inference in multisensory perception",
                          source: "PLoS ONE 2:e943", url: "https://doi.org/10.1371/journal.pone.0000943", free: true,
                          note: "The Bayesian observer that first infers whether the light and the sound came from one cause, which shows why the simple weighted average holds only for small conflicts." },
                        { authors: "Rohde M, van Dam LCJ, Ernst M", year: 2016, title: "Statistically optimal multisensory cue integration: a practical tutorial",
                          source: "Multisensory Research 29:279-317", url: "https://doi.org/10.1163/22134808-00002510",
                          note: "A step-by-step guide for newcomers to designing a cue-integration experiment and fitting psychometric functions to test the optimal model." },
                        { authors: "Battaglia PW, Jacobs RA, Aslin RN", year: 2003, title: "Bayesian integration of visual and auditory signals for spatial localization",
                          source: "Journal of the Optical Society of America A 20:1391-1397", url: "https://doi.org/10.1364/josaa.20.001391",
                          note: "Audiovisual localization in which listeners did weight the cues by reliability, but with an overall bias to rely on vision more than the model predicts. The A8 background page refers to it, in the main text and in Going deeper." },
                        { authors: "Ma WJ, Beck JM, Latham PE, Pouget A", year: 2006, title: "Bayesian inference with probabilistic population codes",
                          source: "Nature Neuroscience 9:1432-1438", url: "https://doi.org/10.1038/nn1790",
                          note: "The theory behind “What the brain might be doing” on the A8 background page: with Poisson-like variability, adding two populations' activity combines their posteriors." },
                        { authors: "Fetsch CR, Pouget A, DeAngelis GC, Angelaki DE", year: 2012, title: "Neural correlates of reliability-based cue weighting during multisensory integration",
                          source: "Nature Neuroscience 15:146-154", url: "https://doi.org/10.1038/nn.2983", free: true,
                          note: "Monkeys reweighted visual and vestibular heading cues as their reliability changed at random, and decoding MSTd neurons predicted the weights, including modest departures from optimal." },
                    ],
                },
                {
                    id: 'A9', launch: '2027-03-10', due: '2027-03-24', light: true,
                    scheduleNote: 'Light assignment, due after spring break.',
                    title: 'A temporal-difference learning agent and the dopamine prediction error',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'learning from surprise, and what dopamine neurons did before learning, after it, and when the juice was left out.' },
                            { at: 'the-model', intro: true, why: 'the value, the error and the weight update, which are the lines you will write, and why the error moves back to the cue.' },
                            { at: 'try-it', why: 'press Play, and watch the error move from the reward to the cue; the other controls can wait.' },
                            { at: 'unreliable-rewards-and-what-dopamine-neurons-do', intro: true, why: 'what to expect when the reward comes on only some trials.' },
                        ],
                        build: [
                            { at: 'values-to-start-from', why: 'the settings the starter uses, and the size the cue error should settle at.' },
                            { at: 'building-it', intro: true, why: 'what the starter gives you, what you write, and the numbers to compare yours with.' },
                            { at: 'what-the-recordings-show', why: 'for your report, not your code: the experiments to set your errors beside.' },
                        ],
                    },
                    question: 'How can a learner predict reward from noisy experience, and what would its error signal look like in the brain?',
                    start: 'Starter code for a task with a cue and a delayed reward, a random interval between trials, and a tapped delay line that marks each time step since the cue. The temporal-difference learning rule is yours to write.',
                    minimum: 'The prediction error at the cue and at the reward, before and after learning, when the reward comes on only 75 percent of trials.',
                    stretch: 'Sweep the reward probability from 0 to 1 and compare the error at the cue, at a reward and at an omitted reward with what dopamine neurons are known to do.',
                    show: 'The prediction error moving from the reward to the cue as the agent learns, and what is left at the reward when it does not always come.',
                    starter: { files: ["starter/a9/a9_starter.py", "starter/a9/a9_starter.m", "starter/a9/a9_params.m", "starter/a9/park_miller.m", "starter/a9/make_session.m", "starter/a9/delay_line.m", "starter/a9/run_td.m", "starter/a9/trial_windows.m", "starter/a9/window_time.m", "starter/a9/plot_error_heatmap.m", "starter/a9/plot_trial_errors.m", "starter/a9/plot_cue_reward.m"], zip: "starter/a9/a9_matlab.zip", note: "There are no data files. The starter builds a 500-trial session with a random interval of 1 to 3 s between trials and the reward on 75 percent of trials. It uses a small seeded Park-Miller generator written out in both languages, so the Python and MATLAB versions run the identical session. The TD rule in run_td is left to the student." },
                    challenges: [
                        { title: "A population that learns the distribution", text: "Run a population of TD learners whose learning rates for positive and negative errors differ, as Dabney and colleagues (2020) proposed for dopamine neurons. Show that their predictions at the reward time spread out to different expectiles of the reward distribution. Then show that the population can tell a reward of 1 given on 75 percent of trials from a reward of 0.75 given every time, which a single learner cannot." },
                        { title: "A clock that is not perfect", text: "Replace the exact tapped delay line with one of two things. One is the microstimuli of Ludvig, Sutton and Kehoe (2008). The other is a delay line whose clock runs at a random speed on each trial, so that the timing error grows with the interval. Measure how this changes the walk from the reward to the cue and the dip at an omitted reward. Then lengthen the delay from cue to reward and measure how the error still left at a reward that comes on every trial grows with the delay, where the exact delay line leaves none." },
                        { title: "Choosing the learning rate", text: "Run a long session with a stable phase, where the reward probability stays at 0.75 for many hundreds of trials, and a volatile phase, where it switches between 0.75 and 0.25 every 50 to 100 trials. For each phase, find the fixed learning rate that minimizes the squared error, measured from the true reward probability, of the prediction one step before the reward (the cue prediction trails a change by about D/α trials, too far behind for blocks this short), and check it against the noise and lag results in the background page's Going deeper. Then let the learning rate adapt to how often the rewards seem to change, in the spirit of Behrens and colleagues (2007), and show that it beats every fixed rate over the whole session." },
                    ],
                    readings: [
                        { required: true, authors: "Schultz W, Dayan P, Montague PR", year: 1997, title: "A neural substrate of prediction and reward",
                          source: "Science 275:1593-1599", url: "https://doi.org/10.1126/science.275.5306.1593",
                          note: "The paper that matched dopamine firing to the TD error; its Figure 1 (reward unpredicted, predicted, and predicted but omitted) is what your model should reproduce." },
                        { authors: "Sutton RS, Barto AG", year: 2018, title: "Reinforcement Learning: An Introduction, 2nd edition, chapters 6 and 15",
                          source: "MIT Press", url: "http://incompleteideas.net/book/the-book-2nd.html", free: true,
                          note: "Chapter 6 derives TD learning and chapter 15 sets out the dopamine correspondence and the delay-line (complete serial compound) representation used here, in a textbook the authors put online free." },
                        { grad: true, authors: "Fiorillo CD, Tobler PN, Schultz W", year: 2003, title: "Discrete coding of reward probability and uncertainty by dopamine neurons",
                          source: "Science 299:1898-1902", url: "https://doi.org/10.1126/science.1077349",
                          note: "The recordings to compare with for the stretch: cue and reward responses scale with reward probability as TD predicts, plus a delay-period ramp, largest at p = 0.5, that the basic model does not produce." },
                        { authors: "Amo R, Matias S, Yamanaka A, Tanaka KF, Uchida N, Watabe-Uchida M", year: 2022, title: "A gradual temporal shift of dopamine responses mirrors the progression of temporal difference error in machine learning",
                          source: "Nature Neuroscience 25:1082-1092", url: "https://doi.org/10.1038/s41593-022-01109-2", free: true,
                          note: "Shows in mice, in dopamine neuron activity and in dopamine release, the gradual backward shift of the response from reward to cue that earlier studies had failed to see, the very thing your heat map shows; free in PMC (PMC9624460)." },
                        { authors: "Dabney W, Kurth-Nelson Z, Uchida N, Starkweather CK, Hassabis D, Munos R, Botvinick M", year: 2020, title: "A distributional code for value in dopamine-based reinforcement learning",
                          source: "Nature 577:671-675", url: "https://doi.org/10.1038/s41586-019-1924-6", free: true,
                          note: "Proposes that dopamine neurons, each scaling positive and negative errors differently, together encode the whole distribution of future reward rather than its mean, and tests it in mouse VTA recordings; the basis of the first optional challenge. Free in PMC (PMC7476215)." },
                        { authors: "Ludvig EA, Sutton RS, Kehoe EJ", year: 2008, title: "Stimulus representation and the timing of reward-prediction errors in models of the dopamine system",
                          source: "Neural Computation 20:3034-3054", url: "https://doi.org/10.1162/neco.2008.11-07-654",
                          note: "Replaces the complete serial compound with microstimuli that grow weaker and more diffuse with time, which improves the fit to dopamine data when rewards are omitted or come early; for the timing challenge." },
                        { authors: "Behrens TEJ, Woolrich MW, Walton ME, Rushworth MFS", year: 2007, title: "Learning the value of information in an uncertain world",
                          source: "Nature Neuroscience 10:1214-1221", url: "https://doi.org/10.1038/nn1954",
                          note: "Shows that people adjust how much each outcome counts (their learning rate) to how volatile the rewards are, and relates this to activity in the anterior cingulate cortex; for the learning-rate challenge." },
                        { authors: "Niv Y, Duff MO, Dayan P", year: 2005, title: "Dopamine, uncertainty and TD learning",
                          source: "Behavioral and Brain Functions 1:6", url: "https://doi.org/10.1186/1744-9081-1-6", free: true,
                          note: "Argues that dopamine's squashed negative errors, averaged over trials, produce the delay-period ramp that Fiorillo and colleagues reported, a ramp whose size depends on the learning rate; for the stretch's ramp test. Open access (PMC1171969)." },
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
                    id: 'A10', launch: '2027-03-24', due: '2027-03-31',
                    title: 'Your own movement noise with a phone accelerometer',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why noise that grows with force matters for how you move.' },
                            { at: 'the-model', intro: true, why: 'the straight line through zero that you are testing, and the line with an intercept beside it.' },
                            { at: 'try-it', why: 'raise each kind of noise in turn, and see what it does to the plot you will make; the Holding loads mode can wait.' },
                            { at: 'what-a-phone-measures', intro: true, why: 'why peak acceleration can stand in for force, without knowing the mass.' },
                        ],
                        build: [
                            { at: 'choosing-the-sizes-and-the-tempo', why: 'the peak acceleration to expect at each size and tempo.' },
                            { at: 'building-it', why: 'how to record, how to find the peaks, and how to fit the two lines and get the intervals.' },
                        ],
                    },
                    question: 'Does the noise in a movement grow with the force behind it? Test the idea of Harris and Wolpert (1998) on yourself.',
                    start: 'The course’s motion-logging page (linked below), which records your phone’s acceleration in time with a metronome and saves it as a CSV file, and starter code that reads the recording and splits it into movement cycles.',
                    minimum: 'Recordings of your hand moving the phone back and forth in time with the metronome at four or more sizes of movement, at one tempo, holding the phone the same way throughout, and the spread of the peak accelerations at each size (every stroke, both ends of the movement) against their mean, with a line through zero and a line with an intercept fitted to the points and a 95% interval for each. With the moving mass and the tempo fixed, acceleration is proportional to force, so this tests the idea without having to know the mass.',
                    stretch: 'Show what signal-dependent noise implies about the best way to move to a target.',
                    show: 'Your plot of the spread of peak acceleration against its mean, and whether it is a straight line through zero.',
                    task: { label: 'The motion-logging page', href: 'tasks/a10.html' },
                    starter: { files: ["starter/a10/a10_starter.py", "starter/a10/a10_starter.m", "starter/a10/load_motion.m", "starter/a10/size_number.m", "starter/a10/gauss_smooth.m", "starter/a10/block_trace.m", "starter/a10/split_cycles.m", "starter/a10/cycle_peaks.m", "starter/a10/summarize.m", "starter/a10/fit_lines.m", "starter/a10/plot_block.m", "starter/a10/plot_sd_vs_mean.m", "starter/a10/a10_sample_motion.csv"], zip: "starter/a10/a10_matlab.zip", note: "Includes a10_sample_motion.csv, four 15 s recordings from a simulated phone (120 clicks a minute, spans of 5 to 40 cm, peaks whose standard deviation is k = 0.07 times their mean) in the logging page's format, so the code runs before you record." },
                    challenges: [
                        { title: "Is the noise in the muscle or in the command?", text: "Repeat the rhythmic test with a small effector (the hand moving the phone from the wrist, forearm still) and a large one (the straight arm swinging from the shoulder), each over the same range of peak accelerations, and do both with your dominant and your non-dominant hand. Because k is a ratio, the different moving masses cancel within each effector. Compare the four k values with confidence intervals. Hamilton and colleagues (2004) found the coefficient of variation smaller in stronger muscle groups with more motor units, which predicts a smaller k at the shoulder than at the wrist. The two hands have similar muscles but different practice, so a difference between them would point to the command rather than the motor-unit pool. Say what a wrist movement, which turns the phone as it moves, does to the columns with gravity, and which columns you trust." },
                        { title: "Separate what you meant from what your muscles did", text: "Some of the spread in your peaks is planned: you moved a little further or faster on some strokes. Use the timing of each stroke, the correlation between successive peaks and the spread of successive differences (within each end of the movement) to split each size's variance into a slow, intended part and a stroke-to-stroke part. Show how k and the intercept change when only the stroke-to-stroke part is kept." },
                        { title: "Same acceleration, different movements", text: "Pure signal-dependent noise says a peak's spread depends only on its size, not on how it was reached. At 90 and 180 clicks a minute, a span four times as large at the slower tempo gives the same peak acceleration: 20 cm at 90 and 5 cm at 180 both give about 2.2 m/s², and 40 cm at 90 and 10 cm at 180 both give about 4.4 m/s². Record all four sizes at both tempos. Fit everything with one shared k and a separate intercept for each tempo, and test whether the two tempos fall on one line where they overlap. The spring-and-damper arm in the background page's Going deeper predicts that they should when the noise is purely signal dependent, even though the force behind a given acceleration changes with tempo. It also predicts that any force-independent part shows up as an intercept that grows as 1/(1 − ω₀²/ω²) at the slower tempo. Say what your intercepts can and cannot tell you about the arm's natural frequency ω₀, and what else could make the tempos disagree (timing errors, a span that is harder to hit at speed, the sensor floor)." },
                    ],
                    readings: [
                        { required: true, authors: "Harris CM, Wolpert DM", year: 1998, title: "Signal-dependent noise determines motor planning",
                          source: "Nature 394:780-784", url: "https://doi.org/10.1038/29528",
                          note: "The paper the assignment tests: it assumes only that motor commands carry noise that grows with their size, and shows that choosing the trajectory that minimizes final-position variance predicts smooth saccade and reach profiles and Fitts's speed-accuracy trade-off." },
                        { grad: true, authors: "Jones KE, Hamilton AF, Wolpert DM", year: 2002, title: "Sources of signal-dependent noise during isometric force production",
                          source: "Journal of Neurophysiology 88:1533-1544", url: "https://doi.org/10.1152/jn.2002.88.3.1533",
                          note: "In the thumb's extensor pollicis longus, force variability rose linearly with mean force in voluntary contractions but stayed constant under electrical stimulation, and a motor-unit pool model showed that orderly recruitment, not a noisy command, makes the line straight." },
                        { authors: "Faisal AA, Selen LP, Wolpert DM", year: 2008, title: "Noise in the nervous system",
                          source: "Nature Reviews Neuroscience 9:292-303", url: "https://doi.org/10.1038/nrn2258", free: true,
                          note: "A free review (PMC2631351) that traces noise from ion channels to behavior and sets motor noise among the other sources, with the principles the nervous system uses to counter it." },
                        { authors: "Hamilton AF, Jones KE, Wolpert DM", year: 2004, title: "The scaling of motor noise with muscle strength and motor unit number in humans",
                          source: "Experimental Brain Research 157:417-430", url: "https://doi.org/10.1007/s00221-004-1856-7",
                          note: "Across four arm muscle groups the coefficient of variation of torque fell as maximum voluntary torque rose, and in simulations it depended mainly on the number of motor units, so a stronger muscle with more units makes a given force more precisely." },
                    ],
                },
                {
                    id: 'A11', launch: '2027-03-31', due: '2027-04-07',
                    title: 'A Kalman-filter reach decoder',
                    primer: { title: 'A matrix primer', href: 'background/matrices.html', note: 'Never had linear algebra, or forgotten it? Start with [the matrix primer](background/matrices.html), about an hour if you work the sums and the questions.' },
                    path: {
                        read: [
                            { at: 'the-idea', why: 'what one neuron says about a reach, and what many say together.' },
                            { at: 'the-model', intro: true, why: 'the two equations, and what each letter stands for.' },
                            { at: 'running-it', why: 'the five lines your filter repeats in every bin. Get the gist now, and come back to them when you write them in code.' },
                            { at: 'try-it', why: 'change the number of neurons, the movement model and the filter\'s lag, so you know what a working decoder looks like.' },
                        ],
                        build: [
                            { at: 'fitting-it', why: 'the four formulas for your fit, and which means to subtract first.' },
                            { at: 'what-to-compute', why: 'how to split and score, and how to divide by a matrix in code.' },
                            { at: 'the-simpler-decoder', why: 'what the starter\'s regression does, since it is what you compare your filter with.' },
                        ],
                    },
                    question: 'How well can intended movement be read out of a noisy population of motor cortex neurons?',
                    start: 'Simulated motor cortex activity during reaches, or an open reaching dataset from DANDI, and starter code for a linear decoder.',
                    minimum: 'A Kalman filter that decodes hand velocity and position from population activity, with its lag chosen on validation reaches, compared with a simpler decoder on test reaches.',
                    stretch: 'Train on one day and test on another, or test with fewer neurons.',
                    show: 'Decoded against true reach paths.',
                    starter: { files: ["starter/a11/a11_starter.py", "starter/a11/a11_starter.m", "starter/a11/simulate_reaches.m", "starter/a11/minjerk.m", "starter/a11/poisson_counts.m", "starter/a11/counts_at_lag.m", "starter/a11/stack_lags.m", "starter/a11/fit_ridge.m", "starter/a11/integrate_velocity.m", "starter/a11/r2_score.m", "starter/a11/fit_kalman.m", "starter/a11/kalman_decode.m", "starter/a11/show_reaches.m", "starter/a11/plot_population.m", "starter/a11/plot_paths.m", "starter/a11/plot_velocity.m"], zip: "starter/a11/a11_matlab.zip", note: "No data files: the starter simulates seeded center-out reaches and 100 cosine-tuned neurons, and fits the regression decoder for you. The MATLAB helper functions, including the two you fill in (fit_kalman.m and kalman_decode.m), sit beside a11_starter.m." },
                    challenges: [
                        { title: "Give the neurons a position signal", text: "Add a position term to each neuron's rate, as some motor cortex cells show, and refit. Measure how the Kalman filter's end-of-reach error and position drift change as the position share of tuning grows from 0 to half, and explain the result with what H can and cannot observe." },
                        { title: "A noise model that follows the rate", text: "Poisson variance rises and falls with the rate, but the page's filter uses one Q. Replace it with a variance set each bin from the predicted rate, or write the point-process filter of Eden and colleagues (2004), and compare it with the standard filter at 10 to 30 neurons, where few cells are pooled and the Gaussian approximation matters most." },
                        { title: "Close the loop", text: "Simulate a user who watches the cursor: each bin the intended velocity points from the decoded cursor toward the target (with a speed limit and a 100 ms delay), the neurons encode that intended velocity, and the cursor moves by the decoded velocity. Compare time to target and success rate for the Kalman filter fit to arm reaches and one refit to the intended velocities, with the cursor position treated as known, as Gilja and colleagues (2012) did, and ask whether offline R squared predicts which decoder steers best." },
                    ],
                    readings: [
                        { authors: "Georgopoulos AP, Kalaska JF, Caminiti R, Massey JT", year: 1982, title: "On the relations between the direction of two-dimensional arm movements and cell discharge in primate motor cortex",
                          source: "Journal of Neuroscience 2:1527-1537", url: "https://doi.org/10.1523/JNEUROSCI.02-11-01527.1982", free: true,
                          note: "The discovery that most direction-tuned motor cortex cells follow a broad cosine of reach direction, the tuning you simulate and the reason one neuron is not enough." },
                        { required: true, authors: "Wu W, Gao Y, Bienenstock E, Donoghue JP, Black MJ", year: 2006, title: "Bayesian population decoding of motor cortical activity using a Kalman filter",
                          source: "Neural Computation 18:80-118", url: "https://doi.org/10.1162/089976606774841585",
                          note: "The full paper on Kalman-filter decoding of hand motion from motor cortex (after a 2002 conference version); A11 builds the same kind of filter. You do not need all 39 pages: read the parts that set up the linear Gaussian model and fit it, the decoding steps, the choice of time lag and the comparison with the linear filter, and skip the rest." },
                        { authors: "Glaser JI, Benjamin AS, Chowdhury RH, Perich MG, Miller LE, Kording KP", year: 2020, title: "Machine learning for neural decoding",
                          source: "eNeuro 7:ENEURO.0506-19.2020", url: "https://doi.org/10.1523/ENEURO.0506-19.2020", free: true,
                          note: "An open-access tutorial on fitting and fairly testing decoders, with Wiener and Kalman filters as baselines on motor cortex data, advice on validation and R2 scoring, and the finding that neural networks beat both." },
                        { grad: true, authors: "Gilja V, Nuyujukian P, Chestek CA, et al.", year: 2012, title: "A high-performance neural prosthesis enabled by control algorithm design",
                          source: "Nature Neuroscience 15:1752-1757", url: "https://doi.org/10.1038/nn.3265", free: true,
                          note: "A Kalman filter refit to intended velocity during closed-loop cursor control in two monkeys, retrained daily on threshold crossings per electrode; read it for why a decoder fit to arm movements underperforms in closed loop." },
                        { authors: "Eden UT, Frank LM, Barbieri R, Solo V, Brown EN", year: 2004, title: "Dynamic analysis of neural encoding by point process adaptive filtering",
                          source: "Neural Computation 16:971-998", url: "https://doi.org/10.1162/089976604773135069",
                          note: "Derives point-process versions of the Kalman filter that take spike probabilities directly instead of Gaussian counts, the generalization the A11 background page's Going deeper section points to." },
                    ],
                },
                {
                    id: 'A12', launch: '2027-04-07', due: '2027-04-14',
                    title: 'Closing the loop from a decision to a simulated body',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'how the decision, the reach and the outcome join into one loop, and the two kinds of feedback.' },
                            { at: 'the-body', why: 'what the simulated hand is, a mass with a push and some damping.' },
                            { at: 'try-it', why: 'watch a finished loop run, and switch each between-trial update on and off.' },
                            { at: 'closing-the-loop-between-trials', intro: true, why: 'the two rules for feeding the outcome back. You need at least one.' },
                        ],
                        build: [
                            { at: 'building-it', why: 'the phases of a trial, how to test the pieces, and the three plots to make.' },
                            { at: 'the-decision', why: 'what to change in your A7 model so it runs one trial and picks a target.' },
                            { at: 'muscle-noise-scoring-and-starting-values', why: 'what counts as a success, and the numbers to start from.' },
                            { at: 'one-time-budget', why: 'what reward rate means, for the second report-out question.' },
                        ],
                    },
                    question: 'Can a decision model drive a simulated body to act reliably, even with noise at every stage?',
                    start: 'Your drift-diffusion model from A7, and starter code for a simple simulated arm: a hand that moves along one line, driven by a noisy motor command.',
                    minimum: 'A loop in which a decision launches a movement and the outcome is fed back.',
                    stretch: 'Add sensory feedback during the movement so it can correct itself.',
                    show: 'The loop running live, and one case where it fails.',
                    starter: { files: ["starter/a12/a12_starter.py", "starter/a12/a12_starter.m", "starter/a12/a12_params.m", "starter/a12/decide.m", "starter/a12/ddm_formulas.m", "starter/a12/min_jerk_plan.m", "starter/a12/feedforward_command.m", "starter/a12/simulate_arm.m", "starter/a12/plot_decisions.m", "starter/a12/plot_reaches.m", "starter/a12/plot_trial.m", "starter/a12/replay_trial.m", "starter/a12/plot_endpoints.m", "starter/a12/plot_run.m", "starter/a12/block_rate.m", "starter/a12/shade_band.m"], zip: "starter/a12/a12_matlab.zip", note: "No data: the arm is simulated, a placeholder decision function stands in until you replace it with your A7 model, and the loop is left for you." },
                    challenges: [
                        { title: "Changes of mind", text: "Keep summing evidence for a fixed pipeline time after the bound is crossed, and reverse the reach with a second minimum-jerk plan of −2D added on top when the total crosses a change-of-mind bound, as in Resulaj and colleagues (2009). Find the pipeline time and second bound that most improve the reward rate, counting the extra time a reversal costs, and show whether changes of mind fix more errors than they cause." },
                        { title: "A Kalman filter that knows about the delay", text: "Replace the Smith predictor with a Kalman filter (as in A11) whose state is extended with the hand's positions over the last τ seconds, sampled every 5 ms so the state stays small, so it weighs each late, noisy measurement against the forward model. Compare the two when the model is wrong (a 1.2 kg hand with a 1 kg model) and as sensory noise grows, and say when trusting the prediction stops paying." },
                        { title: "Learning from reward alone", text: "Give the loop only a success-or-failure signal, not the endpoint error or whether the choice was right, and let it adjust the bound and the amplitude from that signal alone (for example by trying small random changes and keeping the ones that pay). Show how many more trials it needs than learning with the right credit to reach the same success rate, and how much noisier it is: this is the credit-assignment problem a real brain has to solve." },
                    ],
                    readings: [
                        { required: true, authors: "Todorov E, Jordan MI", year: 2002, title: "Optimal feedback control as a theory of motor coordination",
                          source: "Nature Neuroscience 5:1226-1235", url: "https://doi.org/10.1038/nn963",
                          note: "The classic argument that a noisy controller should correct only the errors that threaten the goal, not track one fixed path; read it before you design your stretch-goal controller." },
                        { grad: true, authors: "Resulaj A, Kiani R, Wolpert DM, Shadlen MN", year: 2009, title: "Changes of mind in decision-making",
                          source: "Nature 461:263-266", url: "https://doi.org/10.1038/nature08275", free: true,
                          note: "A drift-diffusion decision reported by moving a handle, where evidence still in the processing pipeline after the bound is crossed can reverse the hand mid-movement; the most direct model of a decision driving a body." },
                        { authors: "Shadmehr R, Krakauer JW", year: 2008, title: "A computational neuroanatomy for motor control",
                          source: "Experimental Brain Research 185:359-381", url: "https://doi.org/10.1007/s00221-008-1280-5", free: true,
                          note: "A free review of forward models, state estimation, optimal control and error-based learning, the pieces of your loop, and where in the brain each might live." },
                        { authors: "Bogacz R, Brown E, Moehlis J, Holmes P, Cohen JD", year: 2006, title: "The physics of optimal decision making: a formal analysis of models of performance in two-alternative forced-choice tasks",
                          source: "Psychological Review 113:700-765", url: "https://doi.org/10.1037/0033-295X.113.4.700",
                          note: "Shows that the diffusion model has a bound that maximizes reward rate; read the reward-rate sections to set up the time budget your decision and movement now share." },
                        { authors: "Miall RC, Weir DJ, Wolpert DM, Stein JF", year: 1993, title: "Is the cerebellum a Smith predictor?",
                          source: "Journal of Motor Behavior 25:203-216", url: "https://doi.org/10.1080/00222895.1993.9942050",
                          note: "Proposes that the cerebellum keeps a forward model of the limb and a model of the loop's delays, the Smith predictor the stretch goal uses; cited in the A12 background page's Going deeper." },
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
                    id: 'A13', launch: '2027-04-14', due: '2027-04-21',
                    title: 'Connect the class system and prepare for demo day',
                    path: {
                        read: [
                            { at: 'the-idea', why: 'why joined parts can behave differently from any one of them.' },
                            { at: 'the-model', why: 'how the noise of each stage is multiplied by the gains after it and added up.' },
                            { at: 'try-it', why: 'turn each stage\'s noise up and down, on a hard stimulus and an easy one, and read the noise budget, which is how much of the output\'s variance each stage causes.' },
                            { at: 'building-it', intro: true, why: 'what your layer is, what the starter already runs for you, and what crosses each boundary.' },
                        ],
                        build: [
                            { at: 'joining-your-layer-to-its-neighbors', why: 'what to agree on at each boundary, how to test your side of it, and how to match time steps.' },
                            { at: 'where-it-comes-together', why: 'which saved run to upload on launch day, which one to copy, and where they go.' },
                            { at: 'if-your-layer-is-the-inputs-the-core-or-the-output', why: 'what carries over from A6, A7, A9 and A12, and what does not. Skip it for the parts.' },
                        ],
                    },
                    question: 'Put together, do the parts, inputs, core and output make a system that behaves reliably?',
                    start: 'Everyone’s code and READMEs in the class repository, a system/ folder there that Dr. Bolding keeps, with the contract for each boundary that the class settles on Apr 14, when A13 launches, and a harness in which every layer has a simple stand-in, so the whole system runs before your layer is in. A layer with no student on it keeps its stand-in.',
                    minimum: 'Your layer, in place of its stand-in, connected to its neighbors and tested against a neighbor’s saved run (or the stand-in’s until theirs is there), with one run of the whole system end to end through it. Dr. Bolding assigns each student one layer (parts, inputs, core or output) at the start of Module 5 (Apr 14). You build it on your own: if someone else has the same layer, each of you builds a separate version to the same contract. Your layer is built from your own work in the module it comes from (parts from Module 1, inputs from Module 2, core from Module 3, output from Module 4).',
                    stretch: 'Find where noise is amplified or canceled as it passes through the system.',
                    show: 'The whole system running, and your part in it.',
                    starter: { files: ["starter/a13/a13_starter.py", "starter/a13/a13_starter.m", "starter/a13/a13_params.m", "starter/a13/stage_seeds.m", "starter/a13/run_system.m", "starter/a13/parts_layer.m", "starter/a13/sensory_input.m", "starter/a13/decide_standin.m", "starter/a13/learn.m", "starter/a13/plan_movement.m", "starter/a13/move_arm.m", "starter/a13/check_boundary.m", "starter/a13/save_boundaries.m", "starter/a13/load_boundaries.m", "starter/a13/boundary_from_file.m", "starter/a13/plot_timeline.m", "starter/a13/spike_bin_counts.m", "starter/a13/hold_values.m", "starter/a13/min_jerk.m", "starter/a13/test_my_layer.m"], zip: "starter/a13/a13_matlab.zip", note: "There is no sample data because everything is simulated. Each run saves a13_my_run.mat, which your neighbors use to test their layers: keep your latest in your own folder in the class repository, and copy a neighbor’s from theirs to put beside yours as a13_neighbor_run.mat." },
                    challenges: [
                        { title: "Better feedback, seen from the whole system", text: "Put your own delay-compensating controller from A12 (the Smith predictor, or the Kalman filter if you did that challenge) into move_arm in place of the starter’s delayed feedback, and leave every other stage as it is. At the starter's 1 cm window nearly every reach already lands on the target it chose, so narrow the window (WIN) to 0.3 cm for both controllers. Then, over a few hundred trials, measure what it changes downstream and upstream: the spread of endpoints, P(hit), and the expected reward V and prediction errors that the core’s learn computes (A9). How much of the gain in endpoint spread survives into P(hit), when a wrong choice misses whatever the arm does? Does V settle higher and do the prediction errors shrink? Then say which stage now limits the system, and whether the whole system is now more reliable than its least reliable stage." },
                        { title: "Noise that layers share", text: "Add an arousal level, drawn once per trial with its own seed and switch, that raises the sensory rates and scales the muscle noise. Measure the covariance this creates between stages. At the starter's 1 cm window nearly every reach lands on the target it chose, so narrow the window (WIN) to 0.3 cm, let arousal vary widely (by half or so) and use about 10,000 trials, since the effect is small. Is a correct choice now more or less likely to land on the target, so that P(hit) differs from P(correct) times P(on the target it chose), with all three counted over the same trials? Then send one shared fluctuation into two stages that both move the endpoint (the plan's amplitude and the muscle gain, say). Show that the noise budget's shares stop adding, and that the sign of the cross term depends on how the fluctuation enters. Say what this means for a budget that assumes independence, and how the frozen-noise method would have to change." },
                        { title: "Does learning from outcomes calm the system or chase its noise?", text: "This takes A9's learning-rate challenge and A12's amplitude update into the whole system; what is new is the lag-1 test, which tells from the errors alone whether a learner under- or over-corrects. Switch the arm's online feedback off for this one (KP and KD at 0): with it on, the endpoint hardly changes with the mass near 1.2 kg, so there is almost no drift to track. Run a few hundred trials in a row, and average over ten or more such runs. Let the hand's mass drift slowly from trial to trial (a random walk in steps of about 0.05 kg, kept between 0.8 and 1.8 kg), and let the output layer learn its reach amplitude from each error, A ← A − β × error, with the error measured along the reach (error_cm times choice). Measure the steady endpoint variance and the lag-1 correlation of successive errors against β. Show that the best rate matches the Kalman gain 2/(1 + √(1 + 4r)) from the background page's Going deeper, with r the ratio of the endpoint noise variance to the drift variance per trial. Show that the lag-1 correlation is zero at that rate, positive below it and negative above it, where learning chases noise. With no drift, show that any learning rate inflates the variance by 2/(2 − βg), where g is how far the endpoint moves per centimeter of planned amplitude (measure it in your system; it is 1 only if the arm and its feedback follow the plan exactly), and that the best rate above is likewise the Kalman gain divided by g." },
                    ],
                    readings: [
                        { required: true, authors: "Osborne LC, Lisberger SG, Bialek W", year: 2005, title: "A sensory source for motor variation",
                          source: "Nature 437:412-416", url: "https://doi.org/10.1038/nature03961", free: true,
                          note: "In monkey smooth pursuit, nearly 92% of the variance in eye trajectory was accounted for by errors in sensing the target's speed, direction and timing plus a small background noise: a noise budget for a whole sensorimotor chain, the kind of question the A13 stretch asks of the class system." },
                        { grad: true, authors: "Churchland MM, Afshar A, Shenoy KV", year: 2006, title: "A central source of movement variability",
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
        { component: 'Weekly builds', detail: 'Code, figure and README in your folder in the class repository', weight: 30 },
        { component: 'Wednesday report-outs', detail: 'The live demo, the figure and the explanation, and the paper critiques you lead', weight: 20 },
        { component: 'Learning log', detail: 'A short weekly entry, a seminar or two written up, and a final log in finals week that shows understanding of every layer, not only the student’s own', weight: 10 },
        { component: 'Review paper', detail: 'On a topic you choose, with a topic and an outline along the way', weight: 20 },
        { component: 'Demo day and the final class system', detail: 'Your layer, and your 10 minutes on demo day', weight: 20 },
    ],
};
