import React, { useEffect, useState } from 'react';
import DashboardLayout from '../../components/DashboardLayout';
import { getComplaints, updateComplaint } from '../../api/operator';
import {
  Alert,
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
  TableWrap,
  Td,
  Th,
  Tr,
  cn,
} from '../../components/ui';
import { CheckIcon, ClockIcon, MessageIcon } from '../../components/icons';
import { sortRows, toggleSort } from '../../lib/table';

const filters = [
  { id: 'all', label: 'All' },
  { id: 'Pending', label: 'Pending' },
  { id: 'Solved', label: 'Solved' },
];

const Complaints = () => {
  const [complaints, setComplaints] = useState([]);
  const [loading, setLoading] = useState(true);
  const [query, setQuery] = useState('');
  const [filter, setFilter] = useState('all');
  const [updatingId, setUpdatingId] = useState(null);
  const [status, setStatus] = useState(null);
  const [sort, setSort] = useState({ key: 'createdAt', direction: 'desc' });

  useEffect(() => {
    const fetchComplaints = async () => {
      try {
        const response = await getComplaints();
        if (response.success) {
          setComplaints(response.data);
        }
      } catch (error) {
        console.error('Failed to fetch complaints:', error);
        setStatus({ tone: 'error', message: 'Could not load complaints.' });
      } finally {
        setLoading(false);
      }
    };

    fetchComplaints();
  }, []);

  const handleStatusChange = async (complaintId) => {
    setUpdatingId(complaintId);
    setStatus(null);

    try {
      const response = await updateComplaint(complaintId, { status: 'Solved' });
      if (response.success) {
        setComplaints((current) =>
          current.map((complaint) =>
            complaint._id === complaintId ? { ...complaint, status: 'Solved' } : complaint
          )
        );
        setStatus({ tone: 'success', message: 'Complaint marked as solved.' });
      }
    } catch (error) {
      console.error('Failed to update complaint:', error);
      setStatus({
        tone: 'error',
        message: error.response?.data?.message || 'Failed to update complaint status.',
      });
    } finally {
      setUpdatingId(null);
    }
  };

  const search = query.trim().toLowerCase();
  const filteredComplaints = complaints.filter((complaint) => {
    const matchesFilter = filter === 'all' || complaint.status === filter;
    const matchesSearch = [
      complaint.reporterId?.fullName,
      complaint.reporterId?.email,
      complaint.description,
      complaint.status,
    ].some((value) => String(value || '').toLowerCase().includes(search));

    return matchesFilter && matchesSearch;
  });

  const pendingCount = complaints.filter((complaint) => complaint.status === 'Pending').length;
  const solvedCount = complaints.filter((complaint) => complaint.status === 'Solved').length;

  const sortedComplaints = sortRows(filteredComplaints, sort, {
    reporter: (complaint) => complaint.reporterId?.fullName || '',
    description: (complaint) => complaint.description,
    status: (complaint) => complaint.status,
    createdAt: (complaint) => new Date(complaint.createdAt).getTime(),
  });

  const handleSort = (key) => setSort((current) => toggleSort(current, key));

  return (
    <DashboardLayout
      eyebrow="Operations"
      title="Complaints"
      description="Passenger and driver feedback reported across the operator's network."
      actions={
        <Badge tone={pendingCount > 0 ? 'amber' : 'green'} dot>
          {pendingCount > 0 ? `${pendingCount} pending` : 'All caught up'}
        </Badge>
      }
    >
      {loading ? (
        <LoadingState />
      ) : (
        <>
          <div className="grid grid-cols-1 gap-4 sm:grid-cols-3">
            <StatCard
              label="Total complaints"
              value={complaints.length}
              hint="All time"
              icon={<MessageIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Pending"
              value={pendingCount}
              hint="Awaiting resolution"
              icon={<ClockIcon className="h-4 w-4" />}
            />
            <StatCard
              label="Solved"
              value={solvedCount}
              hint="Resolved issues"
              icon={<CheckIcon className="h-4 w-4" />}
            />
          </div>

          <div className="mt-6 space-y-3">
            {status && <Alert tone={status.tone}>{status.message}</Alert>}

            <Card>
              <CardHeader
                title="Complaint inbox"
                description={`${filteredComplaints.length} of ${complaints.length} complaints`}
                actions={
                  <div className="flex flex-wrap items-center gap-2">
                    <div className="flex rounded-md border border-line bg-surface-2 p-0.5">
                      {filters.map((item) => (
                        <button
                          key={item.id}
                          type="button"
                          onClick={() => setFilter(item.id)}
                          className={cn(
                            'inline-flex h-7 items-center rounded px-2.5 text-xs font-medium transition-colors',
                            filter === item.id
                              ? 'bg-surface text-ink shadow-sm'
                              : 'text-muted hover:text-ink'
                          )}
                        >
                          {item.label}
                        </button>
                      ))}
                    </div>
                    <SearchInput
                      value={query}
                      onChange={(event) => setQuery(event.target.value)}
                      placeholder="Search complaints..."
                      className="w-full sm:w-56"
                    />
                  </div>
                }
              />

              {filteredComplaints.length === 0 ? (
                <EmptyState
                  icon={<MessageIcon className="h-4 w-4" />}
                  title={complaints.length === 0 ? 'No complaints yet' : 'No matching complaints'}
                  description={
                    complaints.length === 0
                      ? 'Passenger and driver reports will appear here as they are submitted.'
                      : 'Try a different search term or status filter.'
                  }
                />
              ) : (
                <TableWrap>
                  <Table>
                    <thead>
                      <tr>
                        <SortableTh sortKey="reporter" sort={sort} onSort={handleSort}>
                          Reporter
                        </SortableTh>
                        <SortableTh sortKey="description" sort={sort} onSort={handleSort}>
                          Description
                        </SortableTh>
                        <SortableTh sortKey="status" sort={sort} onSort={handleSort}>
                          Status
                        </SortableTh>
                        <SortableTh sortKey="createdAt" sort={sort} onSort={handleSort}>
                          Date
                        </SortableTh>
                        <Th className="text-right">Action</Th>
                      </tr>
                    </thead>
                    <tbody>
                      {sortedComplaints.map((complaint) => (
                        <Tr key={complaint._id}>
                          <Td>
                            <div className="flex items-center gap-2.5">
                              <Avatar
                                name={complaint.reporterId?.fullName}
                                className="h-7 w-7 text-[10px]"
                              />
                              <div className="min-w-0">
                                <p className="truncate text-[13px] font-medium text-ink">
                                  {complaint.reporterId?.fullName || 'Unknown reporter'}
                                </p>
                                <p className="truncate text-xs text-muted">
                                  {complaint.reporterId?.email || 'No email'}
                                  {complaint.reporterRole === 'driver'
                                    ? ' · Driver'
                                    : complaint.reporterRole === 'passenger'
                                      ? ' · Passenger'
                                      : ''}
                                </p>
                              </div>
                            </div>
                          </Td>
                          <Td className="max-w-md">
                            <p className="line-clamp-2 text-[13px] leading-relaxed text-muted">
                              {complaint.description}
                            </p>
                          </Td>
                          <Td>
                            <Badge tone={complaint.status === 'Solved' ? 'green' : 'amber'} dot>
                              {complaint.status}
                            </Badge>
                          </Td>
                          <Td className="whitespace-nowrap text-xs text-muted">
                            {new Date(complaint.createdAt).toLocaleDateString()}
                          </Td>
                          <Td className="text-right">
                            {complaint.status === 'Pending' ? (
                              <Button
                                variant="secondary"
                                size="sm"
                                onClick={() => handleStatusChange(complaint._id)}
                                disabled={updatingId === complaint._id}
                              >
                                <CheckIcon className="h-3.5 w-3.5" />
                                {updatingId === complaint._id ? 'Saving...' : 'Mark solved'}
                              </Button>
                            ) : (
                              <span className="inline-flex items-center gap-1 text-xs text-muted">
                                <CheckIcon className="h-3.5 w-3.5 text-emerald-500" />
                                Resolved
                              </span>
                            )}
                          </Td>
                        </Tr>
                      ))}
                    </tbody>
                  </Table>
                </TableWrap>
              )}
            </Card>
          </div>
        </>
      )}
    </DashboardLayout>
  );
};

export default Complaints;
