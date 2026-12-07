<?php

namespace Tests\Feature\Api\V1;

use App\Models\Company;
use App\Models\Customer;
use App\Models\Task;
use App\Models\User;
use App\Services\CompanyContext;
use App\Services\CompanySelectionService;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Http;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class DailyAssistantTest extends TestCase
{
    use RefreshDatabase;

    public function test_briefing_uses_company_day_and_only_active_company_tasks(): void
    {
        $this->travelTo(now('UTC')->setDate(2026, 11, 16)->setTime(22, 30));
        $user = User::factory()->create(['name' => 'Deniz Kaya']);
        $company = Company::factory()->withOwner($user)->create();
        $company->forceFill(['timezone' => 'Europe/Istanbul'])->save();
        $other = Company::factory()->withOwner($user)->create();
        $this->selectCompany($user, $company);

        $assigned = Task::factory()->forCompany($company)->createdBy($user)->create([
            'scheduled_date' => '2026-11-17', 'scheduled_time' => '12:00',
            'assigned_to' => $user->id,
        ]);
        Task::factory()->forCompany($company)->createdBy($user)->create([
            'scheduled_date' => '2026-11-17', 'scheduled_time' => '09:00',
        ]);
        $done = Task::factory()->forCompany($company)->createdBy($user)->create([
            'scheduled_date' => '2026-11-15', 'completed_at' => '2026-11-16 20:59:59',
        ]);
        Task::factory()->forCompany($company)->createdBy($user)->create([
            'scheduled_date' => '2026-11-16', 'completed_at' => '2026-11-16 21:00:00',
        ]);
        $unfinished = Task::factory()->forCompany($company)->createdBy($user)->create([
            'scheduled_date' => '2026-11-16',
        ]);
        Task::factory()->forCompany($other)->createdBy($user)->create([
            'scheduled_date' => '2026-11-17', 'title' => 'Diğer şirketin görevi',
        ]);

        $this->getJson('/api/v1/assistant/briefing')->assertOk()
            ->assertJsonPath('data.name', 'Deniz')
            ->assertJsonPath('data.date', '2026-11-17')
            ->assertJsonPath('data.today.count', 2)
            ->assertJsonPath('data.today.tasks.0.id', $assigned->id)
            ->assertJsonPath('data.completed.count', 1)
            ->assertJsonPath('data.completed.tasks.0.id', $done->id)
            ->assertJsonPath('data.unfinished.count', 1)
            ->assertJsonPath('data.unfinished.tasks.0.id', $unfinished->id)
            ->assertDontSee('Diğer şirketin görevi');
    }

    public function test_questions_use_local_intents_or_send_only_the_question_to_codex(): void
    {
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        $this->selectCompany($user, $company);
        config(['services.daily_assistant.key' => 'test-key']);
        Http::fake(['https://api.openai.com/v1/responses' => Http::response([
            'status' => 'completed',
            'output' => [['content' => [['type' => 'output_text', 'text' => json_encode([
                'intent' => 'plan', 'name' => null, 'title' => null, 'day' => null,
            ])]]]],
        ])]);

        $uri = '/api/v1/assistant/question';
        $this->postJson($uri, ['question' => 'Dün ne eksik kaldı?'])
            ->assertOk()->assertJsonPath('data.intent', 'unfinished');
        Http::assertNothingSent();

        $this->postJson($uri, ['question' => 'Mesaimi nasıl organize ederiz?'])
            ->assertOk()->assertJsonPath('data.intent', 'plan');
        Http::assertSent(fn ($request) => $request['input'] === 'Mesaimi nasıl organize ederiz?'
            && $request['store'] === false
            && $request['text']['format']['strict'] === true
            && ! isset($request['tools']));
    }

    public function test_elevenlabs_receives_only_a_server_generated_summary_and_returns_audio(): void
    {
        $this->travelTo(now('UTC')->setDate(2026, 11, 28)->setTime(22, 30));
        config([
            'services.elevenlabs.key' => 'test-key',
            'services.elevenlabs.voice_id' => 'testVoice',
            'services.elevenlabs.model' => 'eleven_flash_v2_5',
        ]);
        $user = User::factory()->create(['name' => 'Deniz Kaya']);
        $company = Company::factory()->withOwner($user)->create(['timezone' => 'Europe/Istanbul']);
        $this->selectCompany($user, $company);
        Task::factory()->forCompany($company)->createdBy($user)->create([
            'scheduled_date' => now($company->timezone)->toDateString(),
            'title' => 'Müşteri özel bilgisi',
        ]);

        Http::fake([
            'https://api.elevenlabs.io/*' => Http::response('ID3-example', 200, ['Content-Type' => 'audio/mpeg']),
        ]);
        $this->getJson('/api/v1/assistant/briefing')->assertOk()
            ->assertJsonPath('data.voice_available', true)
            ->assertDontSee('test-key');
        $this->postJson('/api/v1/assistant/speech', ['section' => 'invalid'])->assertUnprocessable();
        Http::assertNothingSent();

        $response = $this->postJson('/api/v1/assistant/speech', ['section' => 'today', 'text' => 'Serbest metin'])
            ->assertOk()->assertHeader('Content-Type', 'audio/mpeg');
        $this->assertSame('ID3-example', $response->getContent());
        Http::assertSentCount(1);
        $sent = Http::recorded()[0][0];
        $this->assertSame('https://api.elevenlabs.io/v1/text-to-speech/testVoice?output_format=mp3_44100_128', $sent->url());
        $this->assertTrue($sent->hasHeader('xi-api-key', 'test-key'));
        $this->assertSame('tr', $sent['language_code']);
        $this->assertSame('Bugünün planında 1 açık iş var.', $sent['text']);
    }

    public function test_speech_with_no_key_makes_no_external_request(): void
    {
        config(['services.elevenlabs.key' => null, 'services.elevenlabs.voice_id' => 'testVoice']);
        $user = User::factory()->create();
        $this->selectCompany($user, Company::factory()->withOwner($user)->create());
        Http::fake();

        $this->getJson('/api/v1/assistant/briefing')->assertOk()
            ->assertJsonPath('data.voice_available', false);
        $this->postJson('/api/v1/assistant/speech', ['section' => 'all'])->assertStatus(503);
        Http::assertNothingSent();
    }

    public function test_customer_command_only_prepares_a_draft_and_confirm_checks_company_before_creating(): void
    {
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        $other = Company::factory()->withOwner($user)->create();
        $this->selectCompany($user, $company);
        Http::fake();
        config(['services.daily_assistant.key' => 'test-key']);

        $this->postJson('/api/v1/assistant/question', ['question' => 'ayşe müşterisini oluştur.'])
            ->assertOk()->assertJsonPath('data.intent', 'create_customer')->assertJsonPath('data.name', 'ayşe');
        $this->assertDatabaseMissing('customers', ['name' => 'Ayşe']);
        $this->assertDatabaseMissing('customers', ['name' => 'ayşe']);
        Http::assertNothingSent();

        $this->postJson('/api/v1/assistant/customers', ['name' => 'Ayşe', 'expected_company_id' => $other->id])
            ->assertConflict();
        $this->assertDatabaseMissing('customers', ['name' => 'Ayşe']);
        $this->postJson('/api/v1/assistant/customers', ['name' => 'Ayşe', 'expected_company_id' => $company->id])
            ->assertCreated()->assertJsonPath('data.name', 'Ayşe');
        $this->assertDatabaseHas('customers', ['name' => 'Ayşe', 'company_id' => $company->id]);
        $this->assertDatabaseMissing('customers', ['name' => 'Ayşe', 'company_id' => $other->id]);
    }

    public function test_payment_command_previews_exact_customer_and_only_confirmation_creates_payment(): void
    {
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        $other = Company::factory()->withOwner($user)->create();
        $customer = Customer::factory()->forCompany($company)->create(['name' => 'Ayşe']);
        Customer::factory()->forCompany($other)->create(['name' => 'Ayşe']);
        Customer::factory()->forCompany($other)->create(['name' => 'Ece']);
        $this->selectCompany($user, $company);

        $draft = $this->postJson('/api/v1/assistant/question', [
            'question' => 'Ayşe müşterisine 150 TL\'lik ödeme koy',
        ])->assertOk()->assertJsonPath('data.intent', 'create_payment')
            ->assertJsonPath('data.amount', '150')
            ->assertJsonPath('data.customer.id', $customer->id)
            ->assertJsonPath('data.company_id', $company->id);
        $this->postJson('/api/v1/assistant/question', ['question' => 'Ece müşterisine 1.250,50 TL ödeme ekle'])
            ->assertOk()->assertJsonPath('data.amount', '1.250,50')
            ->assertJsonPath('data.match', 'missing')->assertJsonPath('data.customer', null);
        $this->assertDatabaseCount('payments', 0);

        $payment = [
            'customer_id' => $customer->id,
            'financial_date' => $draft->json('data.financial_date'),
            'amount_minor' => 15000,
            'currency' => 'TRY',
        ];
        $this->postJson('/api/v1/assistant/payments', $payment + ['expected_company_id' => $other->id])
            ->assertConflict();
        $this->assertDatabaseCount('payments', 0);
        $this->postJson('/api/v1/assistant/payments', $payment + ['expected_company_id' => $company->id])
            ->assertCreated()->assertJsonPath('data.amount_minor', 15000);
        $this->assertDatabaseHas('payments', [
            'company_id' => $company->id, 'customer_id' => $customer->id, 'amount_minor' => 15000,
        ]);
    }

    public function test_polite_commands_and_duplicate_names_keep_writes_as_drafts(): void
    {
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        Customer::factory()->forCompany($company)->create(['name' => 'Ayşe']);
        Customer::factory()->forCompany($company)->create(['name' => 'Ayşe']);
        $this->selectCompany($user, $company);
        Http::fake();

        $this->postJson('/api/v1/assistant/question', ['question' => 'Lütfen Ayşe adlı müşteriyi oluştur.'])
            ->assertOk()->assertJsonPath('data.intent', 'create_customer')
            ->assertJsonPath('data.name', 'Ayşe');
        foreach (["Ayşe'ye 150 TL ödeme ekle lütfen", 'Ayşe’ye 1.250,50 TL ödeme ekle.'] as $command) {
            $this->postJson('/api/v1/assistant/question', ['question' => $command])
                ->assertOk()->assertJsonPath('data.intent', 'create_payment')
                ->assertJsonPath('data.match', 'multiple')->assertJsonPath('data.customer', null);
        }
        $this->assertDatabaseCount('customers', 2);
        $this->assertDatabaseCount('payments', 0);
        Http::assertNothingSent();
    }

    public function test_member_cannot_prepare_or_save_assistant_payment(): void
    {
        $owner = User::factory()->create();
        $member = User::factory()->create();
        $company = Company::factory()->withOwner($owner)->create();
        $company->users()->attach($member, ['role' => 'member']);
        $customer = Customer::factory()->forCompany($company)->create(['name' => 'Ayşe']);
        $this->selectCompany($member, $company);

        $this->postJson('/api/v1/assistant/question', ['question' => "Ayşe'ye 150 TL ödeme ekle"])
            ->assertForbidden();
        $this->postJson('/api/v1/assistant/payments', [
            'expected_company_id' => $company->id,
            'customer_id' => $customer->id,
            'financial_date' => now()->toDateString(),
            'amount_minor' => 15000,
            'currency' => 'TRY',
        ])->assertForbidden();
        $this->assertDatabaseCount('payments', 0);
    }

    public function test_customer_search_is_bounded_and_only_lists_active_company_matches(): void
    {
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        $other = Company::factory()->withOwner($user)->create();
        Customer::factory()->forCompany($company)->state(['name' => 'Ada Kaya'])->count(6)->createMany();
        Customer::factory()->forCompany($other)->create(['name' => 'Ada Private']);
        $this->selectCompany($user, $company);
        Http::fake();

        $this->postJson('/api/v1/assistant/question', ['question' => 'Ada müşterisini bul'])
            ->assertOk()->assertJsonPath('data.intent', 'find_customer')
            ->assertJsonPath('data.has_more', true)->assertJsonCount(5, 'data.customers')
            ->assertDontSee('Ada Private');
        $this->postJson('/api/v1/assistant/question', ['question' => '% müşterisini bul'])
            ->assertOk()->assertJsonCount(0, 'data.customers');
        Http::assertNothingSent();
    }

    public function test_task_draft_uses_company_tomorrow_and_saves_only_after_confirmation(): void
    {
        $this->travelTo(now('UTC')->setDate(2026, 11, 26)->setTime(22, 30));
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        $company->forceFill(['timezone' => 'Europe/Istanbul'])->save();
        $other = Company::factory()->withOwner($user)->create();
        $this->selectCompany($user, $company);
        $this->postJson('/api/v1/assistant/question', ['question' => 'Yarın siparisi hazirla görevi oluştur'])
            ->assertOk()->assertJsonPath('data.intent', 'create_task')
            ->assertJsonPath('data.title', 'siparisi hazirla')
            ->assertJsonPath('data.scheduled_date', '2026-11-28');
        $this->assertDatabaseCount('tasks', 0);
        $input = ['title' => 'siparisi hazirla', 'scheduled_date' => '2026-11-28', 'scheduled_time' => null];
        $this->postJson('/api/v1/assistant/tasks', $input + ['expected_company_id' => $other->id])
            ->assertConflict();
        $this->assertDatabaseCount('tasks', 0);
        $this->postJson('/api/v1/assistant/tasks', $input + ['expected_company_id' => $company->id])
            ->assertCreated()->assertJsonPath('data.title', 'siparisi hazirla');
        $this->assertDatabaseHas('tasks', ['company_id' => $company->id, 'title' => 'siparisi hazirla']);
    }

    public function test_plan_includes_older_overdue_work_and_excludes_completed_future_and_other_company_tasks(): void
    {
        $this->travelTo(now('UTC')->setDate(2026, 11, 27)->setTime(22, 30));
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create(['timezone' => 'Europe/Istanbul']);
        $other = Company::factory()->withOwner($user)->create();
        $this->selectCompany($user, $company);
        $old = Task::factory()->forCompany($company)->createdBy($user)->create(['scheduled_date' => '2026-11-20']);
        $yesterday = Task::factory()->forCompany($company)->createdBy($user)->create(['scheduled_date' => '2026-11-27']);
        Task::factory()->forCompany($company)->createdBy($user)->create(['scheduled_date' => '2026-11-28']);
        Task::factory()->forCompany($company)->createdBy($user)->create(['scheduled_date' => '2026-11-29']);
        Task::factory()->forCompany($company)->createdBy($user)->create(['scheduled_date' => '2026-11-20', 'completed_at' => now()]);
        Task::factory()->forCompany($other)->createdBy($user)->create(['scheduled_date' => '2026-11-19', 'title' => 'Gizli görev']);
        Http::fake();

        $this->postJson('/api/v1/assistant/question', ['question' => 'Günümü planla'])
            ->assertOk()->assertJsonPath('data.intent', 'plan')
            ->assertJsonPath('data.briefing.date', '2026-11-28')
            ->assertJsonPath('data.briefing.plan.count', 3)
            ->assertJsonPath('data.briefing.plan.tasks.0.id', $old->id)
            ->assertJsonPath('data.briefing.plan.tasks.0.scheduled_date', '2026-11-20')
            ->assertJsonPath('data.briefing.plan.tasks.1.id', $yesterday->id)
            ->assertJsonPath('data.briefing.overdue.count', 2)
            ->assertJsonPath('data.briefing.unfinished.count', 1)
            ->assertJsonPath('data.briefing.tomorrow.count', 1)
            ->assertDontSee('Gizli görev');
        $old->forceFill(['completed_at' => now()])->save();
        $this->postJson('/api/v1/assistant/question', ['question' => 'Geciken işler neler?'])
            ->assertOk()->assertJsonPath('data.intent', 'overdue')
            ->assertJsonPath('data.briefing.overdue.count', 1);
        $this->postJson('/api/v1/assistant/question', ['question' => 'Yarın ne var?'])
            ->assertOk()->assertJsonPath('data.intent', 'tomorrow');
        Http::assertNothingSent();
    }

    public function test_missing_fields_can_be_completed_without_saving(): void
    {
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        $other = Company::factory()->withOwner($user)->create();
        $this->selectCompany($user, $company);
        Http::fake();
        $uri = '/api/v1/assistant/question';
        $this->postJson($uri, ['question' => 'Müşteri ekle'])->assertOk()
            ->assertJsonPath('data.intent', 'clarify')->assertJsonPath('data.action', 'create_customer');
        foreach (['Yeni müşteri ekle', 'Bir müşteri eklemek istiyorum'] as $question) {
            $this->postJson($uri, ['question' => $question])->assertOk()
                ->assertJsonPath('data.intent', 'clarify')->assertJsonPath('data.action', 'create_customer');
        }
        $this->postJson($uri, ['question' => 'Deniz adında yeni bir müşteri ekle'])->assertOk()
            ->assertJsonPath('data.intent', 'create_customer')->assertJsonPath('data.name', 'Deniz');
        $this->postJson($uri, ['question' => 'Ayşe Demir', 'follow_up' => 'create_customer', 'expected_company_id' => $company->id])
            ->assertOk()->assertJsonPath('data.intent', 'create_customer')->assertJsonPath('data.name', 'Ayşe Demir');
        $this->postJson($uri, ['question' => 'Yarın Kafe', 'follow_up' => 'create_customer'])
            ->assertOk()->assertJsonPath('data.intent', 'create_customer')->assertJsonPath('data.name', 'Yarın Kafe');
        $this->postJson($uri, ['question' => 'Görev ekle'])->assertOk()
            ->assertJsonPath('data.intent', 'clarify')->assertJsonPath('data.action', 'create_task');
        $this->postJson($uri, ['question' => 'Siparişi hazırla', 'follow_up' => 'create_task'])
            ->assertOk()->assertJsonPath('data.intent', 'create_task')->assertJsonPath('data.title', 'Siparişi hazırla');
        $this->postJson($uri, ['question' => 'Tedarikçiyi bugün ara', 'follow_up' => 'create_task'])
            ->assertOk()->assertJsonPath('data.intent', 'create_task')->assertJsonPath('data.title', 'Tedarikçiyi bugün ara');
        $this->assertDatabaseCount('customers', 0);
        $this->assertDatabaseCount('tasks', 0);
        Http::assertNothingSent();
    }

    public function test_follow_up_rejects_a_changed_company_and_unknown_action(): void
    {
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        $other = Company::factory()->withOwner($user)->create();
        $this->selectCompany($user, $company);
        Http::fake();
        $uri = '/api/v1/assistant/question';
        $this->postJson($uri, ['question' => 'Ayşe', 'follow_up' => 'create_customer', 'expected_company_id' => $other->id])->assertConflict();
        $this->postJson($uri, ['question' => 'Ayşe', 'follow_up' => 'delete_customer'])->assertUnprocessable();
        $this->assertDatabaseCount('customers', 0);
        Http::assertNothingSent();
    }

    public function test_question_rate_limit_blocks_provider_calls_and_returns_retry_after(): void
    {
        $user = User::factory()->create();
        $this->selectCompany($user, Company::factory()->withOwner($user)->create());
        config(['services.daily_assistant.key' => 'test-key']);
        Http::fake();
        for ($attempt = 0; $attempt < 10; $attempt++) {
            $this->postJson('/api/v1/assistant/question', ['question' => 'Ne yapabilirsin?'])->assertOk();
        }
        $this->postJson('/api/v1/assistant/question', ['question' => 'Mesaimi organize eder misin?'])
            ->assertStatus(429)->assertHeader('Retry-After');
        Http::assertNothingSent();
    }

    public function test_language_model_can_only_prepare_validated_drafts_and_never_receives_company_records(): void
    {
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create();
        $this->selectCompany($user, $company);
        Customer::factory()->forCompany($company)->create(['name' => 'Özel kayıt']);
        config(['services.daily_assistant.key' => 'test-key']);
        Http::fake(['https://api.openai.com/v1/responses' => Http::response([
            'status' => 'completed', 'output' => [['content' => [['type' => 'output_text', 'text' => json_encode([
                'intent' => 'create_customer', 'name' => 'Deniz Kaya', 'title' => null, 'day' => null,
            ])]]]],
        ])]);
        $this->postJson('/api/v1/assistant/question', ['question' => 'Deniz Kaya adında yeni bir müşteri açabilir misin?'])
            ->assertOk()->assertJsonPath('data.intent', 'create_customer')->assertJsonPath('data.name', 'Deniz Kaya');
        $this->assertDatabaseCount('customers', 1);
        Http::assertSent(fn ($request) => $request['input'] === 'Deniz Kaya adında yeni bir müşteri açabilir misin?'
            && ! str_contains(json_encode($request->data()), 'Özel kayıt')
            && ! isset($request['tools']) && $request['store'] === false);
    }

    public function test_invalid_incomplete_refused_or_unavailable_model_output_cannot_become_an_action(): void
    {
        $user = User::factory()->create();
        $this->selectCompany($user, Company::factory()->withOwner($user)->create());
        config(['services.daily_assistant.key' => 'test-key']);
        $sequence = Http::fakeSequence('https://api.openai.com/v1/responses');
        foreach ([
            ['status' => 'incomplete', 'output' => []],
            ['status' => 'completed', 'output' => [['content' => [['type' => 'refusal', 'refusal' => 'No']]]]],
            ['status' => 'completed', 'output' => [['content' => [['type' => 'output_text', 'text' => 'not-json']]]]],
            ['status' => 'completed', 'output' => [['content' => [['type' => 'output_text', 'text' => json_encode([
                'intent' => 'delete_customer', 'name' => 'Ayşe', 'title' => null, 'day' => null,
            ])]]]]],
            ['status' => 'completed', 'output' => [['content' => [['type' => 'output_text', 'text' => json_encode([
                'intent' => 'create_task', 'name' => null, 'title' => 'İş', 'day' => 'next_week',
            ])]]]]],
        ] as $response) {
            $sequence->push($response);
            $this->postJson('/api/v1/assistant/question', ['question' => 'İşlerimi düzenlememe yardımcı olur musun?'])
                ->assertOk()->assertJsonPath('data.intent', 'unsupported');
        }
        $sequence->push([], 503);
        $this->postJson('/api/v1/assistant/question', ['question' => 'Mesaim hakkında konuşalım'])
            ->assertOk()->assertJsonPath('data.intent', 'unsupported');
        Http::assertSentCount(6);
        $this->assertDatabaseCount('customers', 0);
        $this->assertDatabaseCount('tasks', 0);
    }

    public function test_date_in_a_natural_task_request_is_not_mistaken_for_a_read_only_question(): void
    {
        $this->travelTo(now('UTC')->setDate(2026, 11, 28)->setTime(22, 30));
        $user = User::factory()->create();
        $company = Company::factory()->withOwner($user)->create(['timezone' => 'Europe/Istanbul']);
        $this->selectCompany($user, $company);
        $question = 'Yarın için bir teslimat görevi açabilir misin?';
        config(['services.daily_assistant.key' => null]);
        Http::fake(['https://api.openai.com/v1/responses' => Http::response([
            'status' => 'completed', 'output' => [['content' => [['type' => 'output_text', 'text' => json_encode([
                'intent' => 'create_task', 'name' => null, 'title' => 'Teslimat', 'day' => 'tomorrow',
            ])]]]],
        ])]);
        $this->postJson('/api/v1/assistant/question', ['question' => $question])
            ->assertOk()->assertJsonPath('data.intent', 'unsupported');
        Http::assertNothingSent();
        config(['services.daily_assistant.key' => 'test-key']);
        $this->postJson('/api/v1/assistant/question', ['question' => $question])
            ->assertOk()->assertJsonPath('data.intent', 'create_task')
            ->assertJsonPath('data.title', 'Teslimat')
            ->assertJsonPath('data.scheduled_date', '2026-11-30');
        $this->assertDatabaseCount('tasks', 0);
    }

    public function test_help_and_destructive_commands_do_not_call_a_provider_or_change_data(): void
    {
        $user = User::factory()->create();
        $this->selectCompany($user, Company::factory()->withOwner($user)->create());
        config(['services.daily_assistant.key' => 'test-key']);
        Http::fake();
        $this->postJson('/api/v1/assistant/question', ['question' => 'Ne yapabilirsin?'])
            ->assertOk()->assertJsonPath('data.intent', 'help');
        $this->postJson('/api/v1/assistant/question', ['question' => 'Bugün tüm müşterileri sil'])
            ->assertOk()->assertJsonPath('data.intent', 'unsupported');
        Http::assertNothingSent();
        $this->assertDatabaseCount('customers', 0);
    }

    private function selectCompany(User $user, Company $company): void
    {
        app(CompanySelectionService::class)->select($user, $company);
        app(CompanyContext::class)->clear();
        Sanctum::actingAs($user);
    }
}
