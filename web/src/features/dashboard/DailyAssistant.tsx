import { useEffect, useRef, useState, type FormEvent } from 'react';
import { Link } from 'react-router-dom';
import { api, ApiError, endpoints, NetworkError, toUserMessage } from '@/lib/api';
import { customerErrorMessage, fieldErrorOf } from '@/features/customers/customerErrors';
import type { AssistantPaymentDraft, AssistantTaskDraft } from '@/types/api';
import './dailyAssistant.css';

const prompts = {
  today: 'Bugün ne yapacağız?',
  completed: 'Dün neler yaptık?',
  unfinished: 'Dünden ne kaldı?',
  overdue: 'Geciken işler',
  tomorrow: 'Yarın ne var?',
  plan: 'Öncelikli işler',
} as const;

type Intent = keyof typeof prompts;
type FollowUp = 'create_customer' | 'find_customer' | 'create_task';
type AssistantAnswer = { intent: Intent | 'unsupported' | 'help'; briefing?: Briefing }
  | { intent: 'clarify'; action: FollowUp; message: string }
  | { intent: 'create_customer'; name: string }
  | { intent: 'find_customer'; customers: { id: number; name: string; customer_no: number }[]; has_more: boolean }
  | ({ intent: 'create_task' } & AssistantTaskDraft)
  | ({ intent: 'create_payment' } & AssistantPaymentDraft);
type TaskPreview = { id: number; title: string; scheduled_time?: string | null; scheduled_date?: string };
type Briefing = { name: string; date: string; voice_available?: boolean }
  & Record<'today' | 'completed' | 'unfinished', { count: number; tasks: TaskPreview[] }>
  & Partial<Record<'overdue' | 'tomorrow' | 'plan', { count: number; tasks: TaskPreview[] }>>;
type VoicePlayback = { request: AbortController; audio?: HTMLAudioElement; url?: string };

function releaseVoice(voice: VoicePlayback | null) {
  if (!voice) return;
  voice.request.abort();
  if (voice.audio) {
    voice.audio.onplaying = voice.audio.onended = voice.audio.onerror = null;
    voice.audio.pause();
  }
  if (voice.url) URL.revokeObjectURL(voice.url);
}

type SpeechInput = {
  lang: string;
  processLocally?: boolean;
  onresult: ((event: { results: ArrayLike<ArrayLike<{ transcript: string }>> }) => void) | null;
  onerror: ((event: { error: string }) => void) | null;
  onend: (() => void) | null;
  start(): void;
  abort(): void;
};

type SpeechInputConstructor = {
  new (): SpeechInput;
  available?: (options: { langs: string[]; processLocally: boolean }) => Promise<string>;
};

function microphoneMessage(error: string) {
  switch (error) {
    case 'not-allowed':
      return 'Mikrofon izni kapalı. Bu sayfa için mikrofon iznini açıp tekrar dene.';
    case 'audio-capture':
      return 'Mikrofon bulunamadı. Windows ses ayarlarında giriş aygıtını kontrol et.';
    case 'no-speech':
      return 'Ses duyamadım. Konuş düğmesine basıp tekrar söyle.';
    case 'network':
    case 'service-not-allowed':
    case 'language-not-supported':
      return 'Türkçe ses tanıma bu tarayıcıda kullanılamıyor. Sayfayı Chrome veya Edge’de açmayı deneyebilir ya da sorunu yazabilirsin.';
    default:
      return 'Ses tanıma şu anda çalışmadı. Sorunu yazabilirsin.';
  }
}

function summary(briefing: Briefing, intent: Intent) {
  const count = briefing[intent]?.count ?? 0;
  switch (intent) {
    case 'today':
      return count ? `Bugünkü planında ${count} açık iş var.` : 'Bugün için açık iş planlanmamış.';
    case 'completed':
      return count ? `Dün tamamlanmış ve hâlâ kapalı olan ${count} iş var.` : 'Dün tamamlanmış ve hâlâ kapalı olan bir iş görünmüyor.';
    case 'unfinished':
      return count ? `Düne planlanan ${count} iş hâlâ açık.` : 'Düne planlanıp açık kalan bir iş yok.';
    case 'overdue':
      return count ? `Geçmiş tarihe planlanan ${count} iş hâlâ açık.` : 'Geçmiş tarihten açık kalan bir iş yok.';
    case 'tomorrow':
      return count ? `Yarın için ${count} açık iş planlanmış.` : 'Yarın için açık iş planlanmamış.';
    case 'plan':
      return count ? `Bugün ve geçmiş tarihler için ${count} açık iş var. Önce geciken işleri, ardından bugünkü planı gözden geçirelim.`
        : 'Bugün veya geçmiş tarihler için açık iş yok. Yeni bir iş planlayabilirsin.';
  }
}

type AssistantProps = {
  name: string;
  companyId: number;
  onCustomerCreated?: () => void;
};

export function DailyAssistant(props: AssistantProps) {
  return <DailyAssistantSession key={props.companyId} {...props} />;
}

function DailyAssistantSession({ name, companyId, onCustomerCreated }: AssistantProps) {
  const [briefing, setBriefing] = useState<Briefing | null>(null);
  const [briefingStatus, setBriefingStatus] = useState<'loading' | 'ready' | 'error'>('loading');
  const [intent, setIntent] = useState<Intent>('today');
  const [view, setView] = useState<'closed' | 'full' | 'answer' | 'help'>('closed');
  const [followUp, setFollowUp] = useState<FollowUp | null>(null);
  const [question, setQuestion] = useState('');
  const [notice, setNotice] = useState('');
  const [listening, setListening] = useState(false);
  const [asking, setAsking] = useState(false);
  const [speechNotice, setSpeechNotice] = useState('');
  const [speaking, setSpeaking] = useState(false);
  const [voiceLoading, setVoiceLoading] = useState(false);
  const [customerDraft, setCustomerDraft] = useState<string | null>(null);
  const [customerResult, setCustomerResult] = useState<{ id: number; name: string } | null>(null);
  const [paymentDraft, setPaymentDraft] = useState<AssistantPaymentDraft | null>(null);
  const [taskDraft, setTaskDraft] = useState<AssistantTaskDraft | null>(null);
  const [customerSearch, setCustomerSearch] = useState<Extract<AssistantAnswer, { intent: 'find_customer' }> | null>(null);
  const [savingCustomer, setSavingCustomer] = useState(false);
  const speech = useRef<SpeechInput | null>(null);
  const utterance = useRef<SpeechSynthesisUtterance | null>(null);
  const voice = useRef<VoicePlayback | null>(null);
  const pendingQuestion = useRef<AbortController | null>(null);
  const pendingCustomer = useRef<AbortController | null>(null);
  const pendingBriefing = useRef<AbortController | null>(null);
  const briefingRevision = useRef(0);
  const host = window as Window & {
    SpeechRecognition?: SpeechInputConstructor;
    webkitSpeechRecognition?: SpeechInputConstructor;
  };
  const Recognition = host.SpeechRecognition ?? host.webkitSpeechRecognition;

  useEffect(() => {
    const request = new AbortController();
    const revision = briefingRevision.current;
    void api.get<Briefing>('/assistant/briefing', { signal: request.signal })
      .then((data) => {
        if (request.signal.aborted || revision !== briefingRevision.current) return;
        setBriefing(data);
        setBriefingStatus('ready');
      })
      .catch(() => { if (!request.signal.aborted && revision === briefingRevision.current) setBriefingStatus('error'); });
    return () => request.abort();
  }, []);

  useEffect(() => () => {
    pendingQuestion.current?.abort();
    pendingCustomer.current?.abort();
    pendingBriefing.current?.abort();
    if (speech.current) {
      speech.current.onresult = speech.current.onerror = speech.current.onend = null;
      speech.current.abort();
      speech.current = null;
    }
    utterance.current = null;
    window.speechSynthesis?.cancel();
    releaseVoice(voice.current);
    voice.current = null;
  }, []);

  const firstName = briefing?.name || name.trim().split(/\s+/)[0];
  function stopSpeaking() {
    utterance.current = null;
    window.speechSynthesis?.cancel();
    const currentVoice = voice.current;
    voice.current = null;
    releaseVoice(currentVoice);
    setVoiceLoading(false);
    setSpeaking(false);
  }

  async function ask(value: string, readAnswer = false) {
    const text = value.trim();
    if (!text || pendingQuestion.current || pendingCustomer.current || pendingBriefing.current) return;
    if (text.length > 300) {
      setNotice('Sorunu 300 karakteri geçmeden tekrar sor.');
      return;
    }
    if (/^(vazgeç|vazgec|iptal|iptal et)[.!]?$/i.test(text)) {
      setFollowUp(null);
      setCustomerDraft(null);
      setPaymentDraft(null);
      setTaskDraft(null);
      setCustomerSearch(null);
      setCustomerResult(null);
      setView('closed');
      setQuestion('');
      stopSpeaking();
      setNotice('İşlemi iptal ettim. Yeni bir şey sorabilirsin.');
      return;
    }
    const request = new AbortController();
    pendingQuestion.current = request;
    setAsking(true);
    setNotice('');
    setSpeechNotice('');
    setCustomerDraft(null);
    setCustomerResult(null);
    setPaymentDraft(null);
    setTaskDraft(null);
    setCustomerSearch(null);
    setView('closed');
    stopSpeaking();
    try {
      const result = await api.post<AssistantAnswer>(
        '/assistant/question', {
          question: text, expected_company_id: companyId,
          ...(followUp ? { follow_up: followUp } : {}),
        }, { signal: request.signal },
      );
      if (request.signal.aborted) return;
      setQuestion('');
      setFollowUp(null);
      if (result.intent === 'clarify') {
        setFollowUp(result.action);
        const message = firstName ? `${firstName}, ${result.message.charAt(0).toLocaleLowerCase('tr-TR')}${result.message.slice(1)}` : result.message;
        setNotice(message);
        if (readAnswer) speakInBrowser(message);
      } else if (result.intent === 'help') {
        setView('help');
      } else if (result.intent === 'create_customer') {
        setView('closed');
        setCustomerDraft(result.name.charAt(0).toLocaleUpperCase('tr-TR') + result.name.slice(1));
      } else if (result.intent === 'find_customer') {
        setView('closed');
        setCustomerSearch(result);
      } else if (result.intent === 'create_task') {
        setView('closed');
        if (result.company_id !== companyId) {
          setNotice('Aktif şirket değişti. Görev komutunu tekrar ver.');
          return;
        }
        setTaskDraft(result);
      } else if (result.intent === 'create_payment') {
        setView('closed');
        if (result.company_id !== companyId) {
          setNotice('Aktif şirket değişti. Ödeme komutunu tekrar ver.');
          return;
        }
        setPaymentDraft(result);
      } else if (result.intent === 'unsupported') {
        setNotice('Bu isteği güvenle hazırlayamadım. “Günümü planla”, “Müşteri ekle” veya “Ne yapabilirsin?” diyebilirsin.');
      } else {
        const fresh = result.briefing ?? briefing;
        if (!fresh || !fresh[result.intent]) {
          setNotice('Güncel planı alamadım. Çekirdeğe dokunarak tekrar yükleyebilirsin.');
          return;
        }
        briefingRevision.current += 1;
        setBriefing(fresh);
        setBriefingStatus('ready');
        setIntent(result.intent);
        setView('answer');
        if (readAnswer) speak([result.intent], fresh);
      }
    } catch (error) {
      if (!request.signal.aborted) setNotice(toUserMessage(error));
    } finally {
      if (pendingQuestion.current === request) {
        pendingQuestion.current = null;
        if (!request.signal.aborted) setAsking(false);
      }
    }
  }

  async function confirmCustomer(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    const customerName = customerDraft?.trim();
    if (!customerName || pendingCustomer.current || pendingQuestion.current) return;

    const request = new AbortController();
    pendingCustomer.current = request;
    setSavingCustomer(true);
    setNotice('');
    try {
      const customer = await endpoints.customers.createFromAssistant(api, {
        name: customerName,
        expected_company_id: companyId,
      }, request.signal);
      if (request.signal.aborted) return;
      setCustomerDraft(null);
      setCustomerResult(customer);
      setQuestion('');
      onCustomerCreated?.();
    } catch (error) {
      if (request.signal.aborted) return;
      if (error instanceof NetworkError || error instanceof ApiError && error.isServerError) {
        setCustomerDraft(null);
        setNotice('Kayıt sonucunu doğrulayamadım. Tekrar eklemeden önce müşteri listesini kontrol et.');
      } else {
        setNotice(fieldErrorOf(error, 'name') ?? customerErrorMessage(error));
      }
    } finally {
      pendingCustomer.current = null;
      if (!request.signal.aborted) setSavingCustomer(false);
    }
  }

  async function listen() {
    if (listening) {
      const input = speech.current;
      speech.current = null;
      if (input) {
        input.onresult = input.onerror = input.onend = null;
        input.abort();
      }
      setListening(false);
      return;
    }
    if (!Recognition) {
      setNotice('Bu tarayıcıda ses tanıma yok. Sorunu yazabilir veya çekirdekten brifingi açabilirsin.');
      return;
    }
    const input = new Recognition();
    speech.current = input;
    input.lang = 'tr-TR';
    stopSpeaking();
    setSpeechNotice('');
    setNotice('');
    setListening(true);
    input.onresult = (event) => {
      if (speech.current !== input) return;
      const text = event.results[0]?.[0]?.transcript ?? '';
      setQuestion(text.slice(0, 300));
      void ask(text, true);
    };
    input.onerror = (event) => {
      if (speech.current === input && event.error !== 'aborted') setNotice(microphoneMessage(event.error));
    };
    input.onend = () => {
      if (speech.current !== input) return;
      speech.current = null;
      setListening(false);
    };
    if ('processLocally' in input && Recognition.available) {
      try {
        input.processLocally = await Recognition.available({ langs: [input.lang], processLocally: true }) === 'available';
      } catch {
        input.processLocally = false;
      }
    }
    if (speech.current !== input) return;
    try {
      input.start();
    } catch {
      speech.current = null;
      setListening(false);
      setNotice('Mikrofonu başlatamadım. Sorunu yazabilirsin.');
    }
  }

  function speak(sections: Intent[], current = briefing) {
    if (!current) return;
    stopSpeaking();
    setSpeechNotice('');
    const text = sections.map((section) => {
      const tasks = current[section]?.tasks.map((task) => task.title).join('. ');
      return [summary(current, section), tasks].filter(Boolean).join(' ');
    }).join(' ');
    const greeting = current.name ? `Merhaba, ${current.name}. ` : '';

    if (current.voice_available) {
      void playElevenLabs(sections.length === 1 ? sections[0] ?? 'all' : 'all', greeting + text);
    } else {
      speakInBrowser(greeting + text);
    }
  }

  async function playElevenLabs(section: Intent | 'all', fallbackText: string) {
    const audio = new Audio();
    const playback: VoicePlayback = { request: new AbortController(), audio };
    voice.current = playback;
    setVoiceLoading(true);

    function finish() {
      if (voice.current !== playback) return false;
      stopSpeaking();
      return true;
    }
    function fallback() {
      if (!finish()) return;
      setSpeechNotice('ElevenLabs sesi açılamadı. Tarayıcı sesi deneniyor.');
      speakInBrowser(fallbackText);
    }

    try {
      const mp3 = await api.postAudio('/assistant/speech', { section }, playback.request.signal);
      if (voice.current !== playback) return;
      playback.url = URL.createObjectURL(mp3);
      audio.onplaying = () => {
        if (voice.current !== playback) return;
        setVoiceLoading(false);
        setSpeaking(true);
      };
      audio.onended = finish;
      audio.onerror = fallback;
      audio.src = playback.url;
      await audio.play();
    } catch {
      fallback();
    }
  }

  function speakInBrowser(text: string) {
    const synth = window.speechSynthesis;
    if (!synth || typeof SpeechSynthesisUtterance === 'undefined') {
      setSpeechNotice('Bu tarayıcı sesli okumayı desteklemiyor. Yanıtı ekrandan okuyabilirsin.');
      return;
    }
    const message = new SpeechSynthesisUtterance(text);
    message.lang = 'tr-TR';
    const turkishVoice = synth.getVoices().find((voice) => /^tr(?:[-_]|$)/i.test(voice.lang));
    if (turkishVoice) message.voice = turkishVoice;
    function finish() {
      if (utterance.current !== message) return false;
      utterance.current = null;
      setSpeaking(false);
      return true;
    }
    message.onstart = () => { if (utterance.current === message) setSpeaking(true); };
    message.onend = finish;
    message.onerror = (event) => {
      if (!finish() || ['canceled', 'interrupted'].includes(event.error)) return;
      setSpeechNotice('Türkçe ses bu tarayıcıda oynatılamadı. Sayfayı Chrome veya Edge’de açmayı deneyebilirsin.');
    };
    utterance.current = message;
    synth.resume();
    synth.speak(message);
  }

  async function startBriefing() {
    if (utterance.current || voice.current) {
      stopSpeaking();
      return;
    }
    if (pendingBriefing.current || pendingCustomer.current || pendingQuestion.current) return;
    setNotice('');
    setFollowUp(null);
    setCustomerDraft(null);
    setCustomerSearch(null);
    setCustomerResult(null);
    setPaymentDraft(null);
    setTaskDraft(null);
    setView('closed');
    setBriefingStatus('loading');
    briefingRevision.current += 1;
    const request = new AbortController();
    pendingBriefing.current = request;
    try {
      const fresh = await api.get<Briefing>('/assistant/briefing', { signal: request.signal });
      if (request.signal.aborted) return;
      setBriefing(fresh);
      setBriefingStatus('ready');
      setView('full');
      speak(fresh.plan ? ['plan', 'completed'] : ['today', 'completed', 'unfinished'], fresh);
    } catch {
      if (!request.signal.aborted) setBriefingStatus('error');
    } finally {
      if (pendingBriefing.current === request) pendingBriefing.current = null;
    }
  }

  function submit(event: FormEvent<HTMLFormElement>) {
    event.preventDefault();
    void ask(question);
  }

  return (
    <section className="ft-assistant" aria-labelledby="ft-assistant-title" data-speaking={speaking}>
      <h2 id="ft-assistant-title">FlowTiger Asistanı</h2>
      <button className="ft-assistant__core" type="button" onClick={startBriefing}
        disabled={briefingStatus === 'loading' || listening || asking || savingCustomer}
        aria-label={speaking || voiceLoading ? 'Brifingi durdur' : briefingStatus === 'error' ? 'Brifingi tekrar yükle' : 'Günlük brifingi başlat'}>
        <span className="ft-assistant__ring" />
        <span className="ft-assistant__ring ft-assistant__ring--inner" />
        <span className="ft-assistant__signal"><i /><i /><i /><i /><i /></span>
      </button>
      <p className="ft-assistant__hint">
        {speaking ? 'Brifing okunuyor' : voiceLoading ? 'Brifingin sesi hazırlanıyor' : listening ? 'Dinliyorum' : asking ? 'Yanıt hazırlanıyor'
          : briefingStatus === 'loading' ? 'Brifing hazırlanıyor'
            : briefingStatus === 'error' ? 'Yeniden yüklemek için dokun' : 'Brifing için çekirdeğe dokun'}
      </p>
      <div className="ft-assistant__command">
        <form className="ft-assistant__form" onSubmit={submit}>
          <input className="ft-input" aria-label="Asistana sorun" value={question} maxLength={300} disabled={savingCustomer || asking || listening}
            onChange={(event) => setQuestion(event.target.value)}
            placeholder={followUp === 'create_task' ? 'Planlanacak işi yaz…' : followUp ? 'Müşterinin adını yaz…' : 'Asistana sor…'} enterKeyHint="send" />
          <button className="ft-assistant__send" type="submit" aria-label="Soruyu gönder"
            disabled={!question.trim() || asking || savingCustomer || listening}><span aria-hidden="true">↑</span></button>
        </form>
        <button type="button" className="ft-assistant__mic" onClick={listen} disabled={asking || savingCustomer}
          aria-pressed={listening} aria-label={listening ? 'Dinlemeyi durdur' : 'Konuş'}>
          <span aria-hidden="true" className="ft-assistant__mic-symbol" />
        </button>
      </div>
      {notice && <p className="ft-assistant__notice" role="status">{notice}</p>}
      {speechNotice && <p className="ft-assistant__notice" role="status">{speechNotice}</p>}
      {briefingStatus === 'error' && <p className="ft-assistant__notice" role="status">Brifing alınamadı.</p>}
      {followUp && <button className="ft-assistant__cancel" type="button"
        disabled={asking || savingCustomer}
        onClick={() => { setFollowUp(null); setNotice(''); setQuestion(''); }}>Bu isteği iptal et</button>}
      {view === 'help' && (
        <div className="ft-assistant__answer" aria-live="polite">
          <h3>{firstName ? `${firstName}, birlikte yapabileceklerimiz` : 'Birlikte yapabileceklerimiz'}</h3>
          <ul className="ft-assistant__examples">
            <li><strong>Gününü planla</strong><span>“Günümü planla” · “Geciken işler neler?”</span></li>
            <li><strong>Yarına hazırlan</strong><span>“Yarın ne var?”</span></li>
            <li><strong>Müşterilerini yönet</strong><span>“Müşteri ekle” · “Ayşe müşterisini bul”</span></li>
            <li><strong>İş planla</strong><span>“Yarın siparişi hazırla görevi oluştur”</span></li>
            <li><strong>Ödeme hazırla</strong><span>“Ayşe müşterisine 150 TL ödeme ekle”</span></li>
          </ul>
          <p>Kayıt işlemlerini önce birlikte kontrol ederiz. Sen kaydetmeden hiçbir taslak işlenmez.</p>
        </div>
      )}
      {customerDraft !== null && (
        <form className="ft-assistant__answer ft-assistant__customer" aria-label="Yeni müşteri önizlemesi" onSubmit={confirmCustomer}>
          <h3>Yeni müşteri</h3>
          <label htmlFor="ft-assistant-customer-name">Müşteri adı</label>
          <input id="ft-assistant-customer-name" className="ft-input" value={customerDraft}
            onChange={(event) => setCustomerDraft(event.target.value)} required maxLength={255} disabled={savingCustomer} />
          <div>
            <button className="ft-button ft-button--secondary" type="button" disabled={savingCustomer}
              onClick={() => { setCustomerDraft(null); setNotice(''); }}>Vazgeç</button>
            <button className="ft-button" type="submit" disabled={savingCustomer || !customerDraft.trim()}>
              {savingCustomer ? 'Kaydediliyor…' : 'Müşteriyi kaydet'}
            </button>
          </div>
        </form>
      )}
      {customerResult && (
        <div className="ft-assistant__answer" role="status">
          <p>{customerResult.name} müşterisi eklendi.</p>
          <Link to={`/app/customers/${customerResult.id}`}>Müşteri kaydını aç</Link>
        </div>
      )}
      {paymentDraft && (
        <div className="ft-assistant__answer" role="status">
          <h3>Ödeme önizlemesi</h3>
          <p>{paymentDraft.customer?.name ?? paymentDraft.name} · {paymentDraft.amount} TL</p>
          {paymentDraft.customer ? (
            <Link to="/app/payments/new" state={{ assistantPayment: paymentDraft }}>
              Ödemeyi incele ve kaydet
            </Link>
          ) : (
            <>
              <p>{paymentDraft.match === 'multiple'
                ? 'Bu adla birden fazla müşteri var. Ödeme formunda doğru müşteriyi seç.'
                : 'Bu adla müşteri bulunamadı. Ödeme formunda kayıtlı müşteriyi seçebilir veya önce müşteriyi ekleyebilirsin.'}</p>
              <Link to="/app/payments/new" state={{ assistantPayment: paymentDraft }}>
                Müşteri seç ve ödemeyi incele
              </Link>
            </>
          )}
        </div>
      )}
      {taskDraft && (
        <div className="ft-assistant__answer" role="status">
          <h3>Görev önizlemesi</h3>
          <p>{taskDraft.title}</p>
          <p>{taskDraft.scheduled_date.split('-').reverse().join('.')}</p>
          <Link to="/app/tasks/new" state={{ assistantTask: taskDraft }}>Görevi incele ve kaydet</Link>
        </div>
      )}
      {customerSearch && (
        <div className="ft-assistant__answer" role="status">
          <h3>Bulunan müşteriler</h3>
          {customerSearch.customers.length === 0 ? <p>Bu adla müşteri bulunamadı.</p> : (
            <ul>{customerSearch.customers.map((customer) => (
              <li key={customer.id}><Link to={`/app/customers/${customer.id}`}>
                {customer.name} · #{customer.customer_no}
              </Link></li>
            ))}</ul>
          )}
          {customerSearch.has_more && <p>İlk 5 eşleşme gösteriliyor. Soyadını da yazarak aramayı daraltabilirsin.</p>}
        </div>
      )}
      {briefing && (view === 'full' || view === 'answer') && (
        <div className="ft-assistant__answer" aria-live="polite">
          {(view === 'full' ? briefing.plan ? ['plan', 'completed'] as const : ['today', 'completed', 'unfinished'] as const : [intent]).map((section) => (
            <div key={section}>
              <h3>{prompts[section]}</h3>
              <p>{summary(briefing, section)}</p>
              {section === 'plan' && (briefing.plan?.count ?? 0) > 0 && <p className="ft-assistant__plan-note">Tarihi geçmiş işler önce gelir. Aynı gün içinde sana atananlar ve planlanan saatler dikkate alınır.</p>}
              {(briefing[section]?.tasks.length ?? 0) > 0 && (
                <ul>
                  {briefing[section]?.tasks.map((task) => (
                    <li key={task.id}>
                      <Link to={`/app/tasks/${task.id}`}>{task.title}</Link>
                      <span>{task.scheduled_date && task.scheduled_date < briefing.date
                        ? task.scheduled_date.split('-').reverse().join('.') : task.scheduled_time?.slice(0, 5)}</span>
                    </li>
                  ))}
                </ul>
              )}
              {(briefing[section]?.count ?? 0) > (briefing[section]?.tasks.length ?? 0) && (
                <Link to={section === 'today' ? '/app/tasks/today' : '/app/tasks'}>Tüm görevlere git</Link>
              )}
            </div>
          ))}
        </div>
      )}
    </section>
  );
}
