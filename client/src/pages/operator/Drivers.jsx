import { useCallback, useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getDrivers } from '../../api/operator';
import {
  Avatar,
  Badge,
  Button,
  Card,
  CardHeader,
  EmptyState,
  LoadingState,
  SearchInput,
  SortableTh,
  StatCard,
  Table,
  TableFilter,
  TableWrap,
  Td,
  Tr,
} from '../../components/ui';
import {
  BusIcon,
  IdCardIcon,
  TrendingIcon,
  UsersIcon,
} from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

// The driver app posts a GPS heartbeat every 10 seconds while online, so the
// operator roster polls on the same cadence to show the real online state.
const REFRESH_INTERVAL_MS = 10000;

const formatLastSeen = (value) => {
  if (!value) return null;
  const date = new Date(value);
  if (Number.isNaN(date.getTime())) return null;

  const seconds = Math.max(0, Math.round((Date.now() - date.getTime()) / 1000));
  if (seconds < 10) return 'just now';
  if (seconds < 60) return `${seconds}s ago`;

  const minutes = Math.floor(seconds / 60);
  if (minutes < 60) return `${minutes}m ago`;

  const hours = Math.floor(minutes / 60);
  if (hours < 24) return `${hours}h ago`;

  return date.toLocaleDateString();
};

const Drivers = () => {
  const [drivers, setDrivers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [lastUpdated, setLastUpdated] = useState(null);
  const [query, setQuery] = useState('');
  const [statusFilter, setStatusFilter] = useState('all');
  const [assignmentFilter, setAssignmentFilter] = useState('all');
  const [sort, setSort] = useState({ key: 'fullName', direction: 'asc' });

  const fetchDrivers = useCallback(async ({ silent = false } = {}) => {
    if (!silent) setRefreshing(true);

    try {
      const response = await getDrivers();
      if (response.success) {
        setDrivers(response.data);
        setLastUpdated(new Date());
      }
    } catch (error) {
      console.error('Failed to fetch drivers:', error);
    } finally {
      setLoading(false);
      if (!silent) setRefreshing(false);
    }
  }, []);

  useEffect(() => {
    fetchDrivers();

    const refreshIfVisible = () => {
      if (document.visibilityState === 'visible') {
        fetchDrivers({ silent: true });
      }
    };

    const interval = window.setInterval(refreshIfVisible, REFRESH_INTERVAL_MS);
    const handleFocus = () => fetchDrivers({ silent: true });

    window.addEventListener('focus', handleFocus);
    document.addEventListener('visibilitychange', refreshIfVisible);

    return () => {
      window.clearInterval(interval);
      window.removeEventListener('focus', handleFocus);
      document.removeEventListener('visibilitychange', refreshIfVisible);
    };
  }, [fetchDrivers]);

  const search = query.trim().toLowerCase();
  const filteredDrivers = drivers.filter((driver) => {
    const matchesSearch = [
      driver.fullName,
      driver.email,
      driver.licenseNumber,
      driver.assignedBusId?.plateNumber,
    ].some((value) => String(value || '').toLowerCase().includes(search));
    const status = driver.isOnline ? 'Online' : 'Offline';
    const matchesStatus = statusFilter === 'all' || status === statusFilter;
    const assignment = driver.assignedBusId ? 'assigned' : 'unassigned';
    const matchesAssignment =
      assignmentFilter === 'all' || assignment === assignmentFilter;

    return matchesSearch && matchesStatus && matchesAssignment;
  });

  const sortedDrivers = sortRows(filteredDrivers, sort, {
    fullName: (driver) => driver.fullName,
    licenseNumber: (driver) => driver.licenseNumber,
    status: (driver) => (driver.isOnline ? 1 : 0),
    assignedBus: (driver) => driver.assignedBusId?.plateNumber || '',
  });

  const handleSort = (key) => setSort((current) => toggleSort(current, key));

  const onlineCount = drivers.filter((driver) => driver.isOnline).length;
  const assignedCount = drivers.filter((driver) => driver.assignedBusId).length;

  return (
    <DashboardLayout
      eyebrow="Fleet"
      title="Drivers"
      description="Driver accounts, live online status from the driver app, and the bus each driver is currently operating."
      actions={
        <>
          <Badge tone={onlineCount > 0 ? 'green' : 'neutral'} dot>
            {onlineCount} online
          </Badge>
        </>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-2 xl:grid-cols-4">
            <StatCard
              label="Total drivers"
              value={drivers.length}
              hint="Operator workforce"
              icon={<UsersIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Online now"
              value={onlineCount}
              hint="Driver app set to online"
              icon={<TrendingIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Assigned"
              value={assignedCount}
              hint="Linked to a bus"
              icon={<BusIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Offline"
              value={drivers.length - onlineCount}
              hint="Driver app set to offline"
              icon={<IdCardIcon className="h-4 w-4" />}
            />
          </div>

          <Card className="mt-6">
            <CardHeader
              title="Driver roster"
              description={`${filteredDrivers.length} of ${drivers.length} drivers`}
              actions={
                <div className="flex flex-wrap items-center gap-2">
                  <Badge tone="green" dot>
                    Live
                  </Badge>
                  {lastUpdated ? (
                    <span className="text-xs text-muted">
                      Updated {formatLastSeen(lastUpdated)}
                    </span>
                  ) : null}
                  <Button
                    variant="secondary"
                    size="sm"
                    onClick={() => fetchDrivers()}
                    disabled={refreshing}
                  >
                    {refreshing ? 'Refreshing...' : 'Refresh'}
                  </Button>
                  <SearchInput
                    value={query}
                    onChange={(event) => setQuery(event.target.value)}
                    placeholder="Search drivers..."
                    className="w-full sm:w-52"
                  />
                  <TableFilter
                    label="Filter by online status"
                    value={statusFilter}
                    onChange={(event) => setStatusFilter(event.target.value)}
                    options={[
                      { value: 'all', label: 'All statuses' },
                      { value: 'Online', label: 'Online' },
                      { value: 'Offline', label: 'Offline' },
                    ]}
                  />
                  <TableFilter
                    label="Filter by bus assignment"
                    value={assignmentFilter}
                    onChange={(event) => setAssignmentFilter(event.target.value)}
                    options={[
                      { value: 'all', label: 'All assignments' },
                      { value: 'assigned', label: 'Bus assigned' },
                      { value: 'unassigned', label: 'Unassigned' },
                    ]}
                  />
                </div>
              }
            />

            {filteredDrivers.length === 0 ? (
              <EmptyState
                icon={<UsersIcon className="h-4 w-4" />}
                title={drivers.length === 0 ? 'No drivers yet' : 'No matching drivers'}
                description={
                  drivers.length === 0
                    ? 'Driver accounts are created from the admin panel.'
                    : 'Try a different name, license number, or bus.'
                }
              />
            ) : (
              <TableWrap>
                <Table>
                  <thead>
                    <tr>
                      <SortableTh sortKey="fullName" sort={sort} onSort={handleSort}>
                        Driver
                      </SortableTh>
                      <SortableTh sortKey="licenseNumber" sort={sort} onSort={handleSort}>
                        License number
                      </SortableTh>
                      <SortableTh sortKey="status" sort={sort} onSort={handleSort}>
                        Status
                      </SortableTh>
                      <SortableTh sortKey="assignedBus" sort={sort} onSort={handleSort}>
                        Assigned bus
                      </SortableTh>
                    </tr>
                  </thead>
                  <tbody>
                    {sortedDrivers.map((driver) => (
                      <Tr key={driver._id}>
                        <Td>
                          <div className="flex items-center gap-3">
                            <Avatar name={driver.fullName} />
                            <div className="min-w-0">
                              <p className="truncate text-[13px] font-medium text-ink">
                                {driver.fullName}
                              </p>
                              <p className="truncate text-xs text-muted">{driver.email}</p>
                            </div>
                          </div>
                        </Td>
                        <Td className="whitespace-nowrap font-mono text-xs text-muted">
                          {driver.licenseNumber || '—'}
                        </Td>
                        <Td>
                          <Badge tone={driver.isOnline ? 'green' : 'neutral'} dot>
                            {driver.isOnline ? 'Online' : 'Offline'}
                          </Badge>
                          <p className="mt-1 whitespace-nowrap text-[11px] text-muted">
                            {driver.isOnline
                              ? driver.lastLocationUpdate
                                ? `GPS ${formatLastSeen(driver.lastLocationUpdate)}`
                                : 'Waiting for GPS'
                              : driver.lastLocationUpdate
                                ? `Last GPS ${formatLastSeen(driver.lastLocationUpdate)}`
                                : 'Not on duty'}
                          </p>
                        </Td>
                        <Td>
                          {driver.assignedBusId ? (
                            <div className="flex items-center gap-2">
                              <BusIcon className="h-3.5 w-3.5 shrink-0 text-faint" />
                              <span className="font-mono text-[13px] text-ink">
                                {driver.assignedBusId.plateNumber}
                              </span>
                              <span className="text-xs text-muted">
                                · {driver.assignedBusId.capacity} seats
                              </span>
                            </div>
                          ) : (
                            <span className="text-xs text-muted">Unassigned</span>
                          )}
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

export default Drivers;
