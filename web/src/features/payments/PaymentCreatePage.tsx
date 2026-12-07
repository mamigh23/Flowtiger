import { useState } from 'react';
import { Link, useLocation, useNavigate } from 'react-router-dom';
import { api, ApiError, endpoints, NetworkError } from '@/lib/api';
import { useCompanies } from '@/lib/company/CompanyContext';
import { ErrorState } from '@/components/ui';
import { todayAsCalendarDay } from '@/features/finance/financeLabels';
import type { AssistantPaymentDraft, PaymentInput } from '@/types/api';
import { PaymentForm } from './PaymentForm';

/**
 * Yeni ödeme.
 *
 * Kayıt oluşunca AYRINTIYA gidilir: kullanıcı sunucunun dağıtım hesabını
 * (`allocated_minor` / `remaining_minor`) orada görür. Listeye dönmek,
 * kullanıcıyı kendi kaydının sonucunu görmeden bırakırdı.
 *
 * `extraTargets` BOŞTUR: henüz bir ödeme yok, dolayısıyla korunması
 * gereken mevcut bir dağıtım hedefi de yok. Seçenekler yalnızca finans
 * ucundan gelir.
 */
export function PaymentCreatePage() {
  const navigate = useNavigate();
  const { state } = useLocation();
  const { activeCompanyId } = useCompanies();
  const draft = (state as { assistantPayment?: AssistantPaymentDraft } | null)?.assistantPayment;
  const [outcomeUnknown, setOutcomeUnknown] = useState(false);

  async function handleSubmit(values: PaymentInput): Promise<void> {
    if (draft && values.customer_id === null) {
      throw new ApiError(422, 'Ödeme için bir müşteri seç.', undefined, {
        customer_id: ['Ödeme için bir müşteri seç.'],
      });
    }
    try {
      const created = await (draft
        ? endpoints.payments.createFromAssistant(api, values, draft.company_id)
        : endpoints.payments.create(api, values));
      navigate(`/app/payments/${created.id}`, { replace: true });
    } catch (error) {
      if (draft && (error instanceof NetworkError || error instanceof ApiError && error.isServerError)) {
        setOutcomeUnknown(true);
      }
      throw error;
    }
  }

  if (outcomeUnknown) {
    return (
      <div className="ft-form-page" role="status">
        <p>Ödemenin kaydedilip kaydedilmediğini doğrulayamadık. Tekrar eklemeden önce ödeme listesini kontrol et.</p>
        <Link to="/app/payments">Ödeme listesini kontrol et</Link>
      </div>
    );
  }

  if (draft && draft.company_id !== activeCompanyId) {
    return (
      <div className="ft-form-page">
        <ErrorState message="Aktif şirket değişti. Ödeme komutunu tekrar ver." />
        <Link to="/app">Asistana dön</Link>
      </div>
    );
  }

  return (
    <PaymentForm
      title="Yeni ödeme"
      submitLabel="Kaydet"
      initialValues={{
        financialDate: draft?.financial_date ?? todayAsCalendarDay(),
        amount: draft?.amount ?? '',
        method: '',
        customerId: draft?.customer ? String(draft.customer.id) : '',
        note: '',
        // Dağıtım satırı UYDURULMAZ: kullanıcı istemeden boş bir satır
        // açmak, doldurulması zorunluymuş izlenimi verirdi.
        allocations: [],
      }}
      extraTargets={[]}
      extraCustomer={draft?.customer}
      requiresCustomer={Boolean(draft)}
      cancelTo="/app/payments"
      onSubmit={handleSubmit}
    />
  );
}
