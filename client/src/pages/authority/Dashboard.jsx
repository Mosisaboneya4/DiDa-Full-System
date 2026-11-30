import React, { useEffect, useState } from 'react';
import { Link } from 'react-router-dom';
import DashboardLayout from '../../components/DashboardLayout';
import { getDashboardStats } from '../../api/authority';
import { Card, CardHeader, LoadingState, StatCard } from '../../components/ui';
import {
  ArrowRightIcon,
  BusIcon,
  ChevronRightIcon,
  MessageIcon,
  RouteIcon,
  ShieldIcon,
  TicketIcon,
} from '../../components/icons';

const quickLinks = [
  {
    to: '/authority/routes',
    label: 'Manage routes',
    description: 'Stops, paths, and network coverage',
    icon: RouteIcon,
  },
  {
    to: '/authority/fares',
    label: 'Fare management',
    description: 'Update fares for the next tap',
    icon: TicketIcon,
  },
  {
    to: '/authority/reports',
    label: 'Audit reports',
    description: 'Trips, revenue, and failed taps',
    icon: ShieldIcon,
  },
];

const AuthorityDashboard = () => {
  const [stats, setStats] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    const fetchStats = async () => {
      try {
        const response = await getDashboardStats();
        if (response.success) {
          setStats(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch stats:', error);
      } finally {
        setLoading(false);
      }
    };

    fetchStats();
  }, []);

  return (
    <DashboardLayout
      eyebrow="Overview"
      title="Authority dashboard"
      description="Network coverage, fleet registration, and service quality."
      actions={
        <Link
          to="/authority/reports"
          className="inline-flex h-9 items-center gap-2 rounded-md border border-line bg-surface px-3.5 text-sm font-medium text-ink shadow-sm transition-colors hover:bg-surface-2"
        >
          Audit reports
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
              label="Total routes"
              value={stats?.totalRoutes || 0}
              hint="Registered network"
              icon={<RouteIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Total buses"
              value={stats?.totalBuses || 0}
              hint="Across all operators"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Active buses"
              value={stats?.activeBuses || 0}
              hint="In service today"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Solved complaints"
              value={`${stats?.solvedComplaints || 0} / ${stats?.totalComplaints || 0}`}
              hint="Service quality"
              icon={<MessageIcon className="h-4 w-4" />}
            />
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Quick actions"
              description="Common network and oversight tasks."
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

export default AuthorityDashboard;
