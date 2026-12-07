import { useState } from 'react';
import { useAuth } from '@/lib/auth/AuthContext';
import { useCompanies } from '@/lib/company/CompanyContext';
import { formatToday } from './greeting';
import { DashboardWelcome } from './DashboardWelcome';
import { DashboardStats } from './DashboardStats';
import { DailyGuide } from './DailyGuide';
import { DailyAssistant } from './DailyAssistant';
import { TodayPlan } from './TodayPlan';
import { RecentActivity } from './RecentActivity';
import { useDashboardData } from './useDashboardData';
import { DashboardClock, DashboardWeather } from './DashboardEnvironment';

/** Günlük yönlendirme önce; işletme sayımları ve geçmiş ikinci planda. */
export function DashboardPage() {
  const { user } = useAuth();
  const { activeCompanyId } = useCompanies();
  const [customerRevision, setCustomerRevision] = useState(0);
  const { todayTasks, recentActivity, counts } = useDashboardData(activeCompanyId, customerRevision);
  const now = new Date();

  return (
    <div className="ft-dashboard ft-dashboard--guided ft-dashboard--console">
      <div className="ft-console">
        <aside className="ft-console__left" aria-label="Tarih, saat ve istatistikler">
          <DashboardClock />
          <div className="ft-console__metrics">
            <p className="ft-console__label">İşletme istatistikleri</p>
            <DashboardStats counts={counts} />
          </div>
        </aside>
        <div className="ft-console__center">
          <DashboardWelcome name={user?.name ?? null} hour={now.getHours()} />
          {activeCompanyId !== null && (
            <DailyAssistant key={activeCompanyId} name={user?.name ?? ''} companyId={activeCompanyId}
              onCustomerCreated={() => setCustomerRevision((revision) => revision + 1)} />
          )}
        </div>
        <DashboardWeather />
      </div>
      <DailyGuide tasks={todayTasks} total={counts.todayTasks} userId={user?.id ?? null} />
      <div className="ft-dashboard__grid">
        {/* Gün sınırını /tasks/today şirketin saat diliminde belirler. */}
        <TodayPlan today={formatToday(now)} panel={todayTasks} />
        <RecentActivity panel={recentActivity} />
      </div>
    </div>
  );
}
