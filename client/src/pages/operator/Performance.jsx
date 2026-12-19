import { useCallback, useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getDriverPerformance } from '../../api/operator';
import {
  Avatar,
  Badge,
  Button,
  Card,
  CardHeader,
  EmptyState,
  LoadingState,
  StatCard,
  Table,
  TableWrap,
  Td,
  Th,
  Tr,
} from '../../components/ui';
import {
  ChartIcon,
  ClockIcon,
  TrendingIcon,
  UsersIcon,
} from '../../components/icons';

const REFRESH_INTERVAL_MS = 15000;

const formatDuration = (value) => {
  const seconds = Math.max(0, Math.round(Number(value) || 0));
  const hours = Math.floor(seconds / 3600);
  const minutes = Math.floor((seconds % 3600) / 60);
  if (hours > 0) return `${hours}h ${minutes}m`;
  if (minutes > 0) return `${minutes}m`;
  return `${seconds}s`;
};

const formatLastTrip = (value) => {
  if (!value) return 'No trips yet';
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return 'No trips yet';
  return date.toLocaleString();
};

const Performance = () => {
  const [data, setData] = useState({ drivers: [], totals: null });
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [lastUpdated, setLastUpdated] = useState(null);

  const fetchPerformance = useCallback(async ({ silent = false } = {}) => {
    if (!silent) setRefreshing(true);

    try {
      const response = await getDriverPerformance();
      if (response.success) {
        setData(response.data);
        setLastUpdated(new Date());
      }
    } catch (error) {
      console.error('Failed to fetch driver performance:', error);
    } finally {
      setLoading(false);
      if (!silent) setRefreshing(false);
    }
  }, []);

  useEffect(() => {
    fetchPerformance();

    const refreshIfVisible = () => {
      if (document.visibilityState === 'visible') {
        fetchPerformance({ silent: true });
      }
    };

    const interval = window.setInterval(refreshIfVisible, REFRESH_INTERVAL_MS);
    window.addEventListener('focus', refreshIfVisible);
    document.addEventListener('visibilitychange', refreshIfVisible);

    return () => {
      window.clearInterval(interval);
      window.removeEventListener('focus', refreshIfVisible);
      document.removeEventListener('visibilitychange', refreshIfVisible);
    };
  }, [fetchPerformance]);

  const drivers = data.drivers || [];
  const totals = data.totals || {
    drivers: 0,
    tripsCompleted: 0,
    passengersServed: 0,
    revenue: 0,
    timeOnlineSeconds: 0,
  };
  const hasPerformance = totals.tripsCompleted > 0;

  return (
    <DashboardLayout
      eyebrow="Fleet"
      title="Driver performance"
      description="Trips completed, passengers served, and time online for every driver."
      actions={
        <div className="flex items-center gap-2">
          {lastUpdated ? (
            <span className="text-xs text-muted">
              Updated {lastUpdated.toLocaleTimeString()}
            </span>
          ) : null}
          <Button
            variant="secondary"
            onClick={() => fetchPerformance()}
            disabled={refreshing}
          >
            {refreshing ? 'Refreshing...' : 'Refresh'}
          </Button>
        </div>
      }
    >
      {loading ? (
        <LoadingState label="Loading driver performance..." />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Trips completed"
              value={totals.tripsCompleted.toLocaleString()}
              hint="Completed fare taps"
              icon={<TrendingIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Passengers served"
              value={totals.passengersServed.toLocaleString()}
              hint="Unique passengers per driver"
              icon={<UsersIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Time online"
              value={formatDuration(totals.timeOnlineSeconds)}
              hint="Accumulated across all drivers"
              icon={<ClockIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Drivers tracked"
              value={totals.drivers.toLocaleString()}
              hint="On the operator roster"
              icon={<ChartIcon className="h-4 w-4" />}
            />
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Performance by driver"
              description={`${drivers.length} driver${drivers.length === 1 ? '' : 's'} on the roster`}
            />

            {!hasPerformance ? (
              <EmptyState
                icon={<ChartIcon className="h-4 w-4" />}
                title="No performance data found"
                description="Metrics will appear here after drivers complete trips with the driver app."
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <Th>Driver</Th>
                      <Th>Status</Th>
                      <Th>Bus</Th>
                      <Th className="text-right">Trips</Th>
                      <Th className="text-right">Passengers</Th>
                      <Th className="text-right">Time online</Th>
                      <Th className="text-right">Revenue</Th>
                      <Th>Last trip</Th>
                    </tr>
                  </thead>
                  <tbody>
                    {drivers.map((driver) => (
                      <Tr key={driver.driverId}>
                        <Td>
                          <div className="flex items-center gap-3">
                            <Avatar name={driver.fullName} />
                            <div className="min-w-0">
                              <p className="truncate text-[13px] font-medium text-ink">
                                {driver.fullName}
                              </p>
                              <p className="truncate text-xs text-muted">
                                {driver.email || driver.licenseNumber || 'Driver'}
                              </p>
                            </div>
                          </div>
                        </Td>
                        <Td>
                          <Badge tone={driver.isOnline ? 'green' : 'neutral'} dot>
                            {driver.isOnline ? 'Online' : 'Offline'}
                          </Badge>
                        </Td>
                        <Td className="whitespace-nowrap font-mono text-xs text-muted">
                          {driver.assignedBus?.plateNumber || 'Unassigned'}
                        </Td>
                        <Td className="text-right text-[13px] text-ink">
                          {driver.tripsCompleted.toLocaleString()}
                        </Td>
                        <Td className="text-right text-[13px] text-ink">
                          {driver.passengersServed.toLocaleString()}
                        </Td>
                        <Td className="whitespace-nowrap text-right text-[13px] text-ink">
                          {formatDuration(driver.timeOnlineSeconds)}
                        </Td>
                        <Td className="whitespace-nowrap text-right text-[13px] text-ink">
                          ETB {Number(driver.revenue || 0).toFixed(2)}
                        </Td>
                        <Td className="whitespace-nowrap text-xs text-muted">
                          {formatLastTrip(driver.lastTripAt)}
                        </Td>
                      </Tr>
                    ))}
                  </tbody>
                </Table>
              </TableWrap>
            )}
          </Card>
        </>
      )}
    </DashboardLayout>
  );
};

export default Performance;
