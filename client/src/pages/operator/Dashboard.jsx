import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import DashboardLayout from '../../components/DashboardLayout';
import { getDashboardStats } from '../../api/operator';
import { Card, CardHeader, LoadingState, StatCard } from '../../components/ui';
import {
  ArrowRightIcon,
  BusIcon,
  ChartIcon,
  ChevronRightIcon,
  IdCardIcon,
  MessageIcon,
  RouteIcon,
  TrendingIcon,
} from '../../components/icons';

const quickLinks = [
  {
    to: '/operator/assign-driver',
    label: 'Assign driver to bus',
    description: 'Pair a driver with a bus and route',
    icon: RouteIcon,
  },
  {
    to: '/operator/revenue',
    label: 'Revenue report',
    description: 'Revenue by bus, route, and driver',
    icon: ChartIcon,
  },
  {
    to: '/operator/performance',
    label: 'Driver performance',
    description: 'Trips, passengers, and time online',
    icon: TrendingIcon,
  },
  {
    to: '/operator/complaints',
    label: 'Complaints',
    description: 'Review and resolve passenger issues',
    icon: MessageIcon,
  },
  {
    to: '/operator/buses',
    label: 'Fleet',
    description: 'Buses, capacity, and assignments',
    icon: BusIcon,
  },
];

const OperatorDashboard = () => {
  const [stats, setStats] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let active = true;

    const fetchStats = async () => {
      try {
        const response = await getDashboardStats();
        if (active && response.success) {
          setStats(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch stats:', error);
      } finally {
        if (active) {
          setLoading(false);
        }
      }
    };

    const refreshIfVisible = () => {
      if (document.visibilityState === 'visible') {
        fetchStats();
      }
    };

    fetchStats();
    const interval = window.setInterval(refreshIfVisible, 15000);
    window.addEventListener('focus', fetchStats);
    document.addEventListener('visibilitychange', refreshIfVisible);

    return () => {
      active = false;
      window.clearInterval(interval);
      window.removeEventListener('focus', fetchStats);
      document.removeEventListener('visibilitychange', refreshIfVisible);
    };
  }, []);

  return (
    <DashboardLayout
      eyebrow="Overview"
      title="Operator dashboard"
      description="Fleet availability, driver presence, and fare revenue in one place."
      actions={
        <Link
          to="/operator/revenue"
          className="inline-flex h-9 items-center gap-2 rounded-md border border-line bg-surface px-3.5 text-sm font-medium text-ink shadow-sm transition-colors hover:bg-surface-2"
        >
          Revenue report
          <ArrowRightIcon className="h-4 w-4" />
        </Link>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Active buses"
              value={stats?.activeBuses || 0}
              hint="Ready for service"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Online drivers"
              value={stats?.onlineDrivers || 0}
              hint="Currently accepting taps"
              icon={<IdCardIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Pending complaints"
              value={stats?.pendingComplaints || 0}
              hint="Awaiting a response"
              icon={<MessageIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Total revenue"
              value={`ETB ${Number(stats?.totalRevenue || 0).toFixed(2)}`}
              hint="Completed NFC fares"
              icon={<TrendingIcon className="h-4 w-4" />}
            />
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Quick actions"
              description="Common fleet and operations tasks."
            />
            <div className="grid grid-cols-1 gap-2 p-4 sm:grid-cols-2">
              {quickLinks.map((item) => {
                const ItemIcon = item.icon;
                return (
                  <Link
                    key={item.to}
                    to={item.to}
                    className="group flex items-center gap-3 rounded-md border border-line bg-surface px-3 py-2.5 transition-colors hover:bg-surface-2"
                  >
                    <span className="flex h-8 w-8 shrink-0 items-center justify-center rounded-md border border-line bg-surface-2 text-muted transition-colors group-hover:text-primary dark:group-hover:text-accent">
                      <ItemIcon className="h-4 w-4" />
                    </span>
                    <span className="min-w-0 flex-1">
                      <span className="block text-[13px] font-medium text-ink">{item.label}</span>
                      <span className="block truncate text-xs text-muted">{item.description}</span>
                    </span>
                    <ChevronRightIcon className="h-4 w-4 shrink-0 text-faint transition-transform group-hover:translate-x-0.5" />
                  </Link>
                );
              })}
            </div>
          </Card>
        </>
      )}
    </DashboardLayout>
  );
};

export default OperatorDashboard;
