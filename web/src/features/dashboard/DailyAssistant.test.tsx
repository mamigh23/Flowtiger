import { act, render, screen, waitFor, within } from '@testing-library/react';
import userEvent from '@testing-library/user-event';
import { MemoryRouter } from 'react-router-dom';
import { expect, it, vi } from 'vitest';
import { DailyAssistant } from './DailyAssistant';

function briefingData() {
  const empty = { count: 0, tasks: [] };
  return { name: 'Deniz', date: '2026-11-28', today: empty, completed: empty, unfinished: empty,
    overdue: empty, tomorrow: empty, plan: empty };
}

it('eksik müşteri adını sorar, sonraki yanıtı taslağa çevirir ve kendiliğinden kaydetmez', async () => {
  const questions: unknown[] = [];
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async (url, init) => {
    if (String(url).endsWith('/assistant/briefing')) return Response.json({ data: briefingData() });
    if (String(url).endsWith('/assistant/question')) {
      questions.push(JSON.parse(String(init?.body)));
      return Response.json({ data: questions.length === 1
        ? { intent: 'clarify', action: 'create_customer', message: 'Müşterinin adı ne?' }
        : { intent: 'create_customer', name: 'Ayşe Demir' } });
    }
    throw new Error('Onaysız yazma isteği');
  });
  try {
    const user = userEvent.setup();
    render(<MemoryRouter><DailyAssistant name="Deniz Kaya" companyId={7} /></MemoryRouter>);
    const input = screen.getByRole('textbox', { name: 'Asistana sorun' });
    await user.type(input, 'Müşteri ekle{Enter}');
    expect(await screen.findByText('Deniz, müşterinin adı ne?')).toBeInTheDocument();
    expect(input).toHaveValue('');
    await user.type(input, 'Ayşe Demir');
    await user.click(screen.getByRole('button', { name: 'Soruyu gönder' }));
    expect(await screen.findByRole('form', { name: 'Yeni müşteri önizlemesi' })).toBeInTheDocument();
    expect(screen.getByRole('textbox', { name: 'Müşteri adı' })).toHaveValue('Ayşe Demir');
    expect(questions).toEqual([
      { question: 'Müşteri ekle', expected_company_id: 7 },
      { question: 'Ayşe Demir', expected_company_id: 7, follow_up: 'create_customer' },
    ]);
  } finally { request.mockRestore(); }
});

it('vazgeç komutu takip sorusunu temizler ve sunucuya kayıt isteği göndermez', async () => {
  const questions: Record<string, unknown>[] = [];
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async (url, init) => {
    if (String(url).endsWith('/assistant/briefing')) return Response.json({ data: briefingData() });
    questions.push(JSON.parse(String(init?.body)));
    return Response.json({ data: questions.length === 1
      ? { intent: 'clarify', action: 'create_customer', message: 'Müşterinin adı ne?' }
      : { intent: 'help' } });
  });
  try {
    const user = userEvent.setup();
    render(<MemoryRouter><DailyAssistant name="Deniz" companyId={7} /></MemoryRouter>);
    const input = screen.getByRole('textbox', { name: 'Asistana sorun' });
    await user.type(input, 'Müşteri ekle{Enter}');
    await screen.findByText('Deniz, müşterinin adı ne?');
    await user.type(input, 'Vazgeç{Enter}');
    expect(await screen.findByText('İşlemi iptal ettim. Yeni bir şey sorabilirsin.')).toBeInTheDocument();
    expect(questions).toHaveLength(1);
    await user.type(input, 'Ne yapabilirsin?{Enter}');
    expect(await screen.findByRole('heading', { name: 'Deniz, birlikte yapabileceklerimiz' })).toBeInTheDocument();
    expect(questions[1]).not.toHaveProperty('follow_up');
  } finally { request.mockRestore(); }
});

it('öncelik yanıtını sayfa açılışındaki önbellekten değil güncel sunucu verisinden gösterir', async () => {
  const fresh = { ...briefingData(), plan: { count: 4, tasks: [
    { id: 91, title: 'Geciken teslimat', scheduled_date: '2026-11-20' },
  ] } };
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async (url) => Response.json({ data:
    String(url).endsWith('/assistant/briefing') ? briefingData() : { intent: 'plan', briefing: fresh },
  }));
  try {
    const user = userEvent.setup();
    render(<MemoryRouter><DailyAssistant name="Deniz" companyId={7} /></MemoryRouter>);
    await user.type(screen.getByRole('textbox', { name: 'Asistana sorun' }), 'Günümü planla{Enter}');
    expect(await screen.findByRole('link', { name: 'Geciken teslimat' })).toHaveAttribute('href', '/app/tasks/91');
    expect(screen.getByText('20.11.2026')).toBeInTheDocument();
    expect(screen.getByText(/Bugün ve geçmiş tarihler için 4 açık iş var/)).toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'Tüm görevlere git' })).toHaveAttribute('href', '/app/tasks');
  } finally { request.mockRestore(); }
});

it('çekirdeğe tekrar dokununca brifingi yeniler ve eski planı göstermez', async () => {
  let loads = 0;
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async () => {
    loads++;
    return Response.json({ data: { ...briefingData(), plan: { count: 1, tasks: [
      { id: loads, title: loads === 1 ? 'Eski iş' : 'Güncel iş' },
    ] } } });
  });
  try {
    const user = userEvent.setup();
    render(<MemoryRouter><DailyAssistant name="Deniz" companyId={7} /></MemoryRouter>);
    const core = screen.getByRole('button', { name: 'Günlük brifingi başlat' });
    await waitFor(() => expect(core).toBeEnabled());
    await user.click(core);
    expect(await screen.findByRole('link', { name: 'Güncel iş' })).toHaveAttribute('href', '/app/tasks/2');
    expect(screen.queryByRole('link', { name: 'Eski iş' })).not.toBeInTheDocument();
    expect(loads).toBe(2);
  } finally { request.mockRestore(); }
});

it('şirket değişince önceki şirkette bekleyen komutun yanıtını ve takip bilgisini atar', async () => {
  let finish: (response: Response) => void = () => {};
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async (url) => {
    if (String(url).endsWith('/assistant/briefing')) return Response.json({ data: briefingData() });
    return new Promise<Response>((resolve) => { finish = resolve; });
  });
  try {
    const user = userEvent.setup();
    const ui = render(<MemoryRouter><DailyAssistant name="Deniz" companyId={7} /></MemoryRouter>);
    await user.type(screen.getByRole('textbox', { name: 'Asistana sorun' }), 'Ayşe müşterisini oluştur{Enter}');
    await waitFor(() => expect(request.mock.calls.some(([url]) => String(url).endsWith('/assistant/question'))).toBe(true));
    ui.rerender(<MemoryRouter><DailyAssistant name="Deniz" companyId={8} /></MemoryRouter>);
    await act(async () => finish(Response.json({ data: { intent: 'create_customer', name: 'Ayşe' } })));
    expect(screen.queryByRole('form', { name: 'Yeni müşteri önizlemesi' })).not.toBeInTheDocument();
    expect(screen.getByRole('textbox', { name: 'Asistana sorun' })).toHaveValue('');
  } finally { request.mockRestore(); }
});

it('geciken ilk yükleme daha yeni soru yanıtındaki planın üzerine yazamaz', async () => {
  let finish: (response: Response) => void = () => {};
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async (url) => {
    if (String(url).endsWith('/assistant/briefing')) return new Promise<Response>((resolve) => { finish = resolve; });
    return Response.json({ data: { intent: 'tomorrow', briefing: { ...briefingData(), tomorrow: {
      count: 1, tasks: [{ id: 55, title: 'Yeni yarın planı' }],
    } } } });
  });
  try {
    const user = userEvent.setup();
    render(<MemoryRouter><DailyAssistant name="Deniz" companyId={7} /></MemoryRouter>);
    await user.type(screen.getByRole('textbox', { name: 'Asistana sorun' }), 'Yarın ne var?{Enter}');
    expect(await screen.findByRole('link', { name: 'Yeni yarın planı' })).toBeInTheDocument();
    await act(async () => finish(Response.json({ data: briefingData() })));
    expect(screen.getByRole('link', { name: 'Yeni yarın planı' })).toBeInTheDocument();
  } finally { request.mockRestore(); }
});

it('çekirdeğe tıklanınca brifingi açar, konuşurken çekirdeği hareketlendirir ve yazılı soruyu yanıtlar', async () => {
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async (url) => {
    if (String(url).endsWith('/assistant/briefing')) {
      return Response.json({
        data: {
          name: 'Deniz', date: '2026-11-17',
          today: { count: 1, tasks: [{ id: 10, title: 'Siparişi hazırla' }] },
          completed: { count: 1, tasks: [{ id: 11, title: 'Ölçü al' }] },
          unfinished: { count: 1, tasks: [{ id: 12, title: 'Teklifi gözden geçir' }] },
        },
      });
    }
    if (String(url).endsWith('/assistant/question')) {
      return Response.json({ data: { intent: 'unfinished' } });
    }
    return new Response(null, { status: 404 });
  });

  class Utterance {
    onstart?: () => void;
    onend?: () => void;
    constructor(public text: string) {}
  }
  const speak = vi.fn<(message: Utterance) => void>();
  vi.stubGlobal('SpeechSynthesisUtterance', Utterance);
  vi.stubGlobal('speechSynthesis', { speak, cancel: vi.fn(), resume: vi.fn(), getVoices: () => [] });

  try {
    const user = userEvent.setup();
    render(<MemoryRouter><DailyAssistant name="Deniz Kaya" companyId={7} /></MemoryRouter>);

    const assistant = screen.getByRole('region', { name: 'FlowTiger Asistanı' });
    const core = within(assistant).getByRole('button', { name: 'Günlük brifingi başlat' });
    expect(within(assistant).queryByRole('link', { name: 'Siparişi hazırla' })).not.toBeInTheDocument();
    await waitFor(() => expect(core).toBeEnabled());
    await user.click(core);
    expect(await within(assistant).findByRole('link', { name: 'Siparişi hazırla' }))
      .toHaveAttribute('href', '/app/tasks/10');

    expect(within(assistant).getByRole('link', { name: 'Ölçü al' })).toBeInTheDocument();
    expect(within(assistant).queryByRole('button', { name: 'Dün neler yaptık?' })).not.toBeInTheDocument();
    const message = speak.mock.calls[0]?.[0];
    if (!message) throw new Error('Brifing seslendirmesi başlamadı.');
    expect(message.text).toContain('Merhaba, Deniz.');
    act(() => message.onstart?.());
    expect(assistant).toHaveAttribute('data-speaking', 'true');
    act(() => message.onend?.());
    expect(assistant).toHaveAttribute('data-speaking', 'false');

    await user.type(within(assistant).getByRole('textbox'), 'Ne eksik kaldı?{Enter}');
    await waitFor(() => expect(within(assistant).queryByText('Dün neler yaptık?')).not.toBeInTheDocument());
    expect(await within(assistant).findByRole('link', { name: 'Teklifi gözden geçir' }))
      .toHaveAttribute('href', '/app/tasks/12');
  } finally {
    request.mockRestore();
    vi.unstubAllGlobals();
  }
});

it('ElevenLabs açıkken ses başladıktan sonra çekirdeği hareketlendirir ve ikinci dokunuşta sesi durdurur', async () => {
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async (url) => {
    if (String(url).endsWith('/assistant/briefing')) {
      const empty = { count: 0, tasks: [] };
      return Response.json({
        data: { name: 'Deniz', date: '2026-11-17', voice_available: true, today: empty, completed: empty, unfinished: empty },
      });
    }
    return new Response('ID3-example', { headers: { 'Content-Type': 'audio/mpeg' } });
  });
  const pause = vi.fn();
  class AudioPlayer {
    onplaying?: () => void;
    pause = pause;
    async play() { this.onplaying?.(); }
  }
  const revoke = vi.fn();
  vi.stubGlobal('Audio', AudioPlayer);
  vi.stubGlobal('URL', class extends URL {
    static createObjectURL = () => 'blob:briefing';
    static revokeObjectURL = revoke;
  });

  try {
    const user = userEvent.setup();
    render(<MemoryRouter><DailyAssistant name="Deniz Kaya" companyId={7} /></MemoryRouter>);
    const assistant = screen.getByRole('region', { name: 'FlowTiger Asistanı' });
    const core = within(assistant).getByRole('button', { name: 'Günlük brifingi başlat' });
    await waitFor(() => expect(core).toBeEnabled());
    await user.click(core);
    await waitFor(() => expect(assistant).toHaveAttribute('data-speaking', 'true'));
    expect(request).toHaveBeenCalledWith(expect.stringContaining('/assistant/speech'), expect.objectContaining({
      body: '{"section":"all"}',
    }));
    await user.click(within(assistant).getByRole('button', { name: 'Brifingi durdur' }));
    expect(assistant).toHaveAttribute('data-speaking', 'false');
    expect(pause).toHaveBeenCalledOnce();
    expect(revoke).toHaveBeenCalledWith('blob:briefing');
  } finally {
    request.mockRestore();
    vi.unstubAllGlobals();
  }
});

it('mikrofondan gelen müşteri komutu kaydetmeden önizleme açar ve onaylanan adı gönderir', async () => {
  const created = vi.fn();
  const request = vi.spyOn(globalThis, 'fetch').mockImplementation(async (url) => {
    if (String(url).endsWith('/assistant/question')) {
      return Response.json({ data: { intent: 'create_customer', name: 'ayşe' } });
    }
    if (String(url).endsWith('/assistant/customers')) {
      return Response.json({ data: { id: 42, name: 'Ayşe Demir' } }, { status: 201 });
    }
    return new Response(null, { status: 404 });
  });
  class Recognition {
    onresult?: (event: { results: { transcript: string }[][] }) => void;
    onend?: () => void;
    start() {
      this.onresult?.({ results: [[{ transcript: 'ayşe müşterisini oluştur' }]] });
      this.onend?.();
    }
  }
  vi.stubGlobal('SpeechRecognition', Recognition);

  try {
    const user = userEvent.setup();
    render(<MemoryRouter><DailyAssistant name="Deniz" companyId={7} onCustomerCreated={created} /></MemoryRouter>);
    await user.click(screen.getByRole('button', { name: 'Konuş' }));

    const preview = await screen.findByRole('form', { name: 'Yeni müşteri önizlemesi' });
    const input = within(preview).getByRole('textbox', { name: 'Müşteri adı' });
    expect(input).toHaveValue('Ayşe');
    expect(request.mock.calls.some(([url]) => String(url).endsWith('/assistant/customers'))).toBe(false);

    await user.type(input, ' Demir');
    await user.click(within(preview).getByRole('button', { name: 'Müşteriyi kaydet' }));
    expect(await screen.findByText('Ayşe Demir müşterisi eklendi.')).toBeInTheDocument();
    expect(screen.getByRole('link', { name: 'Müşteri kaydını aç' })).toHaveAttribute('href', '/app/customers/42');
    expect(request).toHaveBeenCalledWith(expect.stringContaining('/assistant/customers'), expect.objectContaining({
      body: '{"name":"Ayşe Demir","expected_company_id":7}',
    }));
    expect(created).toHaveBeenCalledOnce();
  } finally {
    request.mockRestore();
    vi.unstubAllGlobals();
  }
});
